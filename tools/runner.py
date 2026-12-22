"""Finds, compiles and runs everything there is to test. Used by test.py.

For a project folder with rtl/ and sim/ it:
  1. compiles all VHDL files, in dependency order
  2. checks that every module in rtl/ has a testbench
  3. runs every testbench and a synthesis check on every module, in parallel

A testbench passes only if it reaches finish_test (see sim/tb_pkg.vhd).
If sim/tb_x.py exists next to sim/tb_x.vhd, its functions are called too:
  prepare(out)  before the simulation, to write input files
  check(out)    after it, to compare the results; it raises if they are wrong
'out' is the folder the simulation runs in: build/sim/tb_x.

To run a testbench several times with different generics, tb_x.py can define
  RUNS = {"name": {"GENERIC": value}, ...}
Then 'out' is build/sim/tb_x/name, so out.name tells which run it is.
"""
import importlib.util
import json
import os
import re
import shutil
import subprocess
import time
from concurrent.futures import ThreadPoolExecutor, as_completed
from dataclasses import dataclass
from pathlib import Path

STD = "--std=08"
# Half the processor's threads, so the computer stays usable.
WORKERS = max(1, (os.cpu_count() or 2) // 2)
# Whatever else runs on the computer goes first. Only Windows knows this setting.
LOW_PRIORITY = getattr(subprocess, "BELOW_NORMAL_PRIORITY_CLASS", 0)
TIMEOUT_S = 600


@dataclass
class Result:
    name: str
    ok: bool
    seconds: float = 0.0
    detail: str = ""


def find_ghdl():
    found = os.environ.get("GHDL") or shutil.which("ghdl")
    if found:
        return found
    # winget only updates PATH for terminals opened after the install
    packages = Path(os.environ.get("LOCALAPPDATA", "")) / "Microsoft/WinGet/Packages"
    for exe in packages.glob("ghdl.ghdl*/bin/ghdl.exe"):
        return str(exe)
    raise SystemExit("GHDL not found. Install it with: winget install ghdl.ghdl.ucrt64.mcode")


def _names(pattern, text):
    return [n.lower() for n in re.findall(pattern, text, re.IGNORECASE | re.MULTILINE)]


def entities(path):
    return _names(r"^\s*entity\s+(\w+)\s+is", path.read_text(encoding="utf-8"))


def in_dependency_order(files):
    """Sort the files so that everything used through 'work.x' comes first."""
    defines, uses = {}, {}
    for f in files:
        text = re.sub(r"--.*", "", f.read_text(encoding="utf-8"))
        uses[f] = _names(r"\bwork\.(\w+)", text)
        for unit in _names(r"^\s*(?:entity|package)\s+(\w+)\s+is", text):
            defines[unit] = f
    ordered = []

    def visit(f, path=()):
        if f in ordered or f in path:
            return
        for unit in uses[f]:
            if unit in defines:
                visit(defines[unit], path + (f,))
        ordered.append(f)

    for f in files:
        visit(f)
    return ordered


class Project:
    def __init__(self, root):
        self.root = Path(root).resolve()
        self.rtl = sorted((self.root / "rtl").glob("*.vhd"))
        self.sim = sorted((self.root / "sim").glob("*.vhd"))
        self.build = self.root / "build"
        self.work = self.build / "work"
        self.ghdl = find_ghdl()
        self.modules = [e for f in self.rtl for e in entities(f)]
        self.testbenches = [f.stem for f in self.sim
                            if f.stem.startswith("tb_") and f.stem in entities(f)]

    def _ghdl(self, command, *args, cwd=None):
        return subprocess.run(
            [self.ghdl, command, STD, f"--workdir={self.work}", *map(str, args)],
            cwd=cwd or self.root, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            encoding="utf-8", errors="replace", timeout=TIMEOUT_S, creationflags=LOW_PRIORITY)

    def compile(self):
        start = time.time()
        shutil.rmtree(self.work, ignore_errors=True)
        self.work.mkdir(parents=True, exist_ok=True)
        run = self._ghdl("-a", *in_dependency_order(self.rtl + self.sim))
        # Warnings count too: what GHDL only warns about, Vivado may refuse.
        ok = run.returncode == 0 and "warning:" not in run.stdout
        return Result("compile", ok, time.time() - start, run.stdout)

    def missing_testbenches(self):
        return [Result(m, False, detail=f"{m} has no testbench (expected sim/tb_{m}.vhd)")
                for m in self.modules if f"tb_{m}" not in self.testbenches]

    def synth(self, module):
        start = time.time()
        run = self._ghdl("--synth", module)
        return Result(f"synth {module}", run.returncode == 0, time.time() - start,
                      "" if run.returncode == 0 else run.stdout)

    def runs(self, testbench):
        """The runs of a testbench: (testbench, name of the run, generics)."""
        runs = getattr(self._load_partner(testbench), "RUNS", {"": {}})
        return [(testbench, name, generics) for name, generics in runs.items()]

    def run(self, testbench, out, generics=None):
        """Run a compiled testbench in the folder 'out'. Returns (ok, what it printed)."""
        run = self._ghdl("-r", testbench, "--ieee-asserts=disable-at-0",
                         *[f"-g{k}={v}" for k, v in (generics or {}).items()], cwd=out)
        if run.returncode == 0 and "TEST DONE" not in run.stdout:
            return False, run.stdout + "\nthe testbench did not reach finish_test"
        return run.returncode == 0, run.stdout

    def simulate(self, testbench, run_name="", generics=None):
        """Run one testbench inside its own folder and return its result."""
        start = time.time()
        out = self.build / "sim" / testbench / run_name
        shutil.rmtree(out, ignore_errors=True)  # old results must not pass a new test
        out.mkdir(parents=True, exist_ok=True)
        try:
            self._partner(testbench, "prepare", out)
            ok, log = self.run(testbench, out, generics)
            if ok:
                self._partner(testbench, "check", out)
        except subprocess.TimeoutExpired:
            log, ok = f"stopped after {TIMEOUT_S} s", False
        except Exception as error:  # a failed check in the Python partner
            log, ok = f"{type(error).__name__}: {error}", False
        return Result(f"{testbench} {run_name}".strip(), ok, time.time() - start, log)

    def _load_partner(self, testbench):
        path = self.root / "sim" / f"{testbench}.py"
        if not path.exists():
            return None
        spec = importlib.util.spec_from_file_location(testbench, path)
        module = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(module)
        return module

    def _partner(self, testbench, function, out):
        getattr(self._load_partner(testbench), function, lambda out: None)(out)


def show(result):
    print(f"{'PASS' if result.ok else 'FAIL'}  {result.name}  ({result.seconds:.1f} s)", flush=True)
    if not result.ok:
        print("      " + "\n      ".join(result.detail.strip().splitlines()[-15:]), flush=True)


def matches(name, only):
    """Is one of the words in 'only' part of the name? Without words everything matches."""
    return not only or any(word in name for word in only)


def read_times(build):
    """How long everything took last time, by name. Empty if that is not known."""
    try:
        return json.loads((build / "times.json").read_text())
    except (OSError, ValueError):
        return {}


def longest_first(names, times):
    """The best order for running in parallel: nobody waits for a long test at the end."""
    return sorted(names, key=lambda name: -times.get(name, float("inf")))


def run_suite(root, only=()):
    """Test everything that matches 'only'. Returns 0 if all passed, else 1."""
    project = Project(root)
    results = [project.compile()]
    show(results[0])
    if results[0].ok:
        for missing in project.missing_testbenches():
            results.append(missing)
            show(missing)
        with ThreadPoolExecutor(WORKERS) as pool:
            work = {f"{t} {name}".strip(): (project.simulate, t, name, generics)
                    for bench in project.testbenches if matches(bench, only)
                    for t, name, generics in project.runs(bench)}
            work.update({f"synth {m}": (project.synth, m) for m in project.modules if matches(m, only)})
            times = read_times(project.build)
            jobs = [pool.submit(*work[name]) for name in longest_first(work, times)]
            for job in as_completed(jobs):
                results.append(job.result())
                show(results[-1])
        if only and not jobs:
            results.append(Result("filter", False, detail=f"nothing matches '{' '.join(only)}'"))
            show(results[-1])
        times.update({r.name: round(r.seconds, 2) for r in results})
        (project.build / "times.json").write_text(json.dumps(times, indent=1))
    failed = [r.name for r in results if not r.ok]
    print(f"\n{len(results) - len(failed)} passed, {len(failed)} failed"
          + (": " + ", ".join(failed) if failed else ""))
    return 1 if failed else 0
