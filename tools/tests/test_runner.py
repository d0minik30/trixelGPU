"""Tests for the test runner: it must notice every kind of broken test."""
import contextlib
import io
import shutil
import tempfile
import unittest
from pathlib import Path

import runner

TB_PKG = Path(__file__).resolve().parents[2] / "sim" / "tb_pkg.vhd"

INVERTER = """
library ieee;
use ieee.std_logic_1164.all;
entity inverter is
  port (a : in std_logic; y : out std_logic);
end entity;
architecture rtl of inverter is
begin
  y <= {expr};
end architecture;
"""

TB = """
library ieee;
use ieee.std_logic_1164.all;
use work.tb_pkg.all;
entity tb_inverter is end entity;
architecture sim of tb_inverter is
  signal a, y : std_logic := '0';
begin
  dut : entity work.inverter port map (a => a, y => y);
  process
  begin
    a <= '1';
    wait for 1 ns;
    {body}
  end process;
end architecture;
"""

CHECK = "check(y = '0', \"y must be 0\");"


class RunnerTest(unittest.TestCase):
    def setUp(self):
        self.root = Path(tempfile.mkdtemp())
        self.addCleanup(shutil.rmtree, self.root, ignore_errors=True)
        (self.root / "rtl").mkdir()
        (self.root / "sim").mkdir()
        shutil.copy(TB_PKG, self.root / "sim")
        self.write("rtl/inverter.vhd", INVERTER.format(expr="not a"))
        self.write("sim/tb_inverter.vhd", TB.format(body=CHECK + " finish_test;"))

    def write(self, name, text):
        (self.root / name).write_text(text, encoding="utf-8")

    def run_suite(self):
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            code = runner.run_suite(self.root)
        return code, out.getvalue()

    def assert_fails_with(self, text):
        code, out = self.run_suite()
        self.assertEqual(code, 1, out)
        self.assertIn(text, out)

    def test_good_module_passes(self):
        code, out = self.run_suite()
        self.assertEqual(code, 0, out)
        self.assertIn("PASS  tb_inverter", out)
        self.assertIn("PASS  synth inverter", out)

    def test_wrong_logic_fails(self):
        self.write("rtl/inverter.vhd", INVERTER.format(expr="a"))
        self.assert_fails_with("y must be 0")

    def test_testbench_that_never_finishes_fails(self):
        self.write("sim/tb_inverter.vhd", TB.format(body="wait;"))
        self.assert_fails_with("did not reach finish_test")

    def test_syntax_error_fails(self):
        self.write("rtl/inverter.vhd", INVERTER.format(expr="not not (a"))
        self.assert_fails_with("inverter.vhd")

    def test_compiler_warning_fails(self):
        # GHDL accepts this, other tools may not
        self.write("rtl/early.vhd", """
            package early is
              function two return natural;
              constant FOUR : natural := 2 * two;
            end package;
            package body early is
              function two return natural is begin return 2; end function;
            end package body;""")
        self.assert_fails_with("before elaborated")

    def test_non_synthesizable_code_fails(self):
        self.write("rtl/inverter.vhd", INVERTER.format(expr="not a when a = '1'"))  # a latch
        self.assert_fails_with("FAIL  synth inverter")

    def test_module_without_testbench_fails(self):
        (self.root / "sim" / "tb_inverter.vhd").unlink()
        self.assert_fails_with("inverter has no testbench")

    def test_helper_entities_in_sim_are_not_run_as_testbenches(self):
        self.write("sim/helper.vhd", INVERTER.format(expr="not a").replace("inverter", "helper"))
        code, out = self.run_suite()
        self.assertEqual(code, 0, out)

    def test_filter_takes_several_names(self):
        self.assertTrue(runner.matches("tb_ram_sdp", []))  # no names: everything
        self.assertTrue(runner.matches("tb_ram_sdp", ["divider", "ram"]))
        self.assertFalse(runner.matches("tb_ram_sdp", ["divider", "project"]))

    def test_longest_run_starts_first(self):
        # Runs without a known time could be long, so they start before all others.
        times = {"tb_a": 1.5, "tb_b fast": 0.2, "tb_b slow": 30.0}
        names = ["tb_a", "tb_b fast", "tb_b slow", "tb_new"]
        self.assertEqual(runner.longest_first(names, times), ["tb_new", "tb_b slow", "tb_a", "tb_b fast"])

    def test_times_are_remembered(self):
        self.run_suite()
        times = runner.read_times(self.root / "build")
        self.assertIn("tb_inverter", times)
        self.assertGreater(times["tb_inverter"], 0)
        (self.root / "build/times.json").write_text("broken")
        self.assertEqual(runner.read_times(self.root / "build"), {})
        code, out = self.run_suite()
        self.assertEqual(code, 0, out)

    def test_filter_that_matches_nothing_fails(self):
        with contextlib.redirect_stdout(io.StringIO()) as out:
            code = runner.run_suite(self.root, ["invertre"])
        self.assertEqual(code, 1, out.getvalue())
        self.assertIn("nothing matches 'invertre'", out.getvalue())

    def test_python_partner_can_fail_a_testbench(self):
        self.write("sim/tb_inverter.py",
                   "def check(out):\n    raise AssertionError('3 pixels differ')\n")
        self.assert_fails_with("3 pixels differ")

    def test_several_runs_with_different_generics(self):
        self.write("sim/tb_inverter.vhd",
                   TB.format(body="check(LEVEL < 3, \"level is too high\"); finish_test;")
                   .replace("tb_inverter is end", "tb_inverter is generic (LEVEL : integer := 0); end"))
        self.write("sim/tb_inverter.py",
                   "RUNS = {'low': {'LEVEL': 1}, 'high': {'LEVEL': 3}}\n"
                   "def prepare(out):\n    (out / out.name).write_text('')\n")
        code, out = self.run_suite()
        self.assertEqual(code, 1, out)
        self.assertIn("PASS  tb_inverter low", out)
        self.assertIn("FAIL  tb_inverter high", out)
        self.assertIn("level is too high", out)
        for name in ("low", "high"):
            self.assertTrue((self.root / "build/sim/tb_inverter" / name / name).exists())

    def test_output_of_an_earlier_run_is_not_reused(self):
        old = self.root / "build" / "sim" / "tb_inverter" / "frame.ppm"
        old.parent.mkdir(parents=True)
        old.write_text("left over")
        self.write("sim/tb_inverter.py",
                   "def check(out):\n    (out / 'frame.ppm').read_text()\n")
        self.assert_fails_with("FileNotFoundError")

    def test_python_partner_can_prepare_input_files(self):
        self.write("sim/tb_inverter.py",
                   "def prepare(out):\n    (out / 'in.txt').write_text('hi')\n"
                   "def check(out):\n    assert (out / 'in.txt').read_text() == 'hi'\n")
        code, out = self.run_suite()
        self.assertEqual(code, 0, out)


if __name__ == "__main__":
    unittest.main()
