"""Run all tests:  python tools/test.py

Give part of a name to run only the matching ones:  python tools/test.py framebuffer
"""
import sys
import unittest
from pathlib import Path

TOOLS = Path(__file__).resolve().parent
sys.path[:0] = [str(TOOLS), str(TOOLS.parent / "model")]
sys.dont_write_bytecode = True

import runner  # noqa: E402


def main():
    only = sys.argv[1] if len(sys.argv) > 1 else ""
    tools_ok = True
    if not only:
        print("Python tools:", flush=True)
        suite = unittest.defaultTestLoader.discover(str(TOOLS / "tests"), top_level_dir=str(TOOLS))
        tools_ok = unittest.TextTestRunner(sys.stdout, verbosity=0).run(suite).wasSuccessful()
        print("\nVHDL:", flush=True)
    vhdl_code = runner.run_suite(TOOLS.parent, only)
    return 0 if tools_ok and vhdl_code == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
