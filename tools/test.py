"""Run all tests:  python tools/test.py

Give part of a name to run only the matching VHDL ones:  python tools/test.py framebuffer
"""
import subprocess
import sys
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
PATHS = [str(TOOLS), str(TOOLS.parent / "model")]
sys.path[:0] = PATHS
sys.dont_write_bytecode = True

import runner  # noqa: E402


def start_python_tests():
    code = (f"import sys, unittest; sys.path[:0] = {PATHS!r}; "
            f"unittest.main(module=None, argv=['', 'discover', '-s', {str(TOOLS / 'tests')!r}, "
            f"'-t', {str(TOOLS)!r}])")
    return subprocess.Popen([sys.executable, "-B", "-c", code], stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, encoding="utf-8", errors="replace")


def main():
    only = sys.argv[1] if len(sys.argv) > 1 else ""
    # The Python tests do not depend on the VHDL ones, so both run at the same time.
    python_tests = None if only else start_python_tests()
    code = runner.run_suite(TOOLS.parent, only)
    if python_tests:
        output, _ = python_tests.communicate()
        ok = python_tests.returncode == 0
        print("\nPython tests: " + (output.strip().splitlines()[-3] if ok else "FAILED\n" + output))
        code = code or (0 if ok else 1)
    return code


if __name__ == "__main__":
    sys.exit(main())
