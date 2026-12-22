"""Runs Vivado.

  python tools/fpga.py              build the bitstream and show the results
  python tools/fpga.py --stage 2    the same, and write them into docs/PLAN.md
  python tools/fpga.py project      only create the project, to open it in Vivado
  python tools/fpga.py program      load the finished bitstream into the board
"""
import argparse
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build"
sys.path.insert(0, str(ROOT / "model"))

import mesh  # noqa: E402

SCRIPTS = {"build": "build.tcl", "project": "create_project.tcl", "program": "program.tcl"}


def convert_models(folder):
    """Turn every model in assets/ into memory files, which the design reads."""
    folder.mkdir(parents=True, exist_ok=True)
    for path in sorted((ROOT / "assets").glob("*.obj")):
        mesh.save_mem(mesh.load_obj(path), folder / path.stem)


def find_vivado():
    found = os.environ.get("VIVADO") or shutil.which("vivado")
    if found:
        return found
    installed = []
    for base in (Path("C:/AMDDesignTools"), Path("C:/Xilinx")):
        installed += base.glob("*/Vivado/bin/vivado.bat")
        installed += base.glob("Vivado/*/bin/vivado.bat")
    if installed:
        return str(max(installed, key=lambda path: re.findall(r"\d{4}\.\d", str(path))))
    raise SystemExit("Vivado not found. If it is installed, set the environment variable "
                     "VIVADO to the full path of vivado.bat.")


def read_utilization(text):
    """Return {'bram': (used, available), 'dsp': ..., 'lut': ...} from Vivado's report."""
    names = {"bram": "Block RAM Tile", "dsp": "DSPs", "lut": "Slice LUTs"}
    result = {}
    columns = []
    for line in text.splitlines():
        cells = [cell.strip() for cell in line.strip().strip("|").split("|")]
        if "Used" in cells and "Available" in cells:
            columns = cells
        for key, name in names.items():
            if columns and cells[0] == name and key not in result:
                used = float(cells[columns.index("Used")])
                result[key] = (int(used) if used.is_integer() else used,
                               int(cells[columns.index("Available")]))
    missing = [name for key, name in names.items() if key not in result]
    if missing:
        raise ValueError("not found in the utilization report: " + ", ".join(missing))
    return result


def timing_text(setup, hold):
    if setup < 0:
        return f"FAILS, {-setup:.2f} ns too slow"
    if hold < 0:
        return f"FAILS, hold time by {-hold:.2f} ns"
    return f"passes, {setup:.2f} ns to spare"


def fill_in(plan, stage, used, timing):
    """Return the text of PLAN.md with the results of one stage filled in."""
    cells = [f"{used[key][0]} ({100 * used[key][0] / used[key][1]:.0f}%)"
             for key in ("bram", "dsp", "lut")]
    row = f"| {stage} | " + " | ".join(cells + [timing]) + " |"
    start = plan.index("| Stage | Block RAM (of 135)")
    before, table = plan[:start], plan[start:]
    table, count = re.subn(rf"(?m)^\| {stage} \|.*$", lambda _: row, table, count=1)
    if not count:
        raise ValueError(f"the table has no row for stage {stage}")
    return before + table


def main():
    parser = argparse.ArgumentParser(description=__doc__,
                                     formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("action", nargs="?", default="build", choices=SCRIPTS)
    parser.add_argument("--stage", type=int, help="write the results into docs/PLAN.md")
    options = parser.parse_args()

    convert_models(BUILD / "models")
    timing_file = BUILD / "reports" / "timing.txt"
    if options.action == "build":
        timing_file.unlink(missing_ok=True)  # never report an old result
    command = [find_vivado(), "-mode", "batch", "-notrace",
               "-source", str(ROOT / "vivado" / SCRIPTS[options.action])]
    if subprocess.run(command, cwd=BUILD).returncode != 0:
        return "Vivado stopped with an error, see above."
    if options.action != "build":
        return 0

    used = read_utilization((BUILD / "reports" / "utilization.rpt").read_text(encoding="utf-8"))
    slack = dict(line.split() for line in timing_file.read_text().splitlines())
    timing = timing_text(float(slack["setup"]), float(slack["hold"]))
    for key, name in (("bram", "Block RAM"), ("dsp", "DSP"), ("lut", "LUT")):
        print(f"{name:10s} {used[key][0]} of {used[key][1]}")
    print(f"{'100 MHz':10s} {timing}")
    if options.stage:
        plan = ROOT / "docs" / "PLAN.md"
        text = fill_in(plan.read_text(encoding="utf-8"), options.stage, used, timing)
        plan.write_text(text, encoding="utf-8", newline="\n")
    return 0 if timing.startswith("passes") else 1


if __name__ == "__main__":
    sys.exit(main())
