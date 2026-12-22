"""Tests for the Vivado scripts and for reading Vivado's reports.

Vivado itself is not needed. Its commands are replaced by stand-ins that only
write down how they were called, so typing errors and wrong paths are found, but
not a misunderstanding of what a Vivado command does.
"""
import tempfile
import tkinter
import unittest
from pathlib import Path

import fpga

ROOT = Path(__file__).resolve().parents[2]

UTILIZATION = """
1. Slice Logic
+----------------------------+------+-------+------------+-----------+-------+
|          Site Type         | Used | Fixed | Prohibited | Available | Util% |
+----------------------------+------+-------+------------+-----------+-------+
| Slice LUTs                 |  412 |     0 |          0 |     63400 |  0.65 |
|   LUT as Logic             |  400 |     0 |          0 |     63400 |  0.63 |
+----------------------------+------+-------+------------+-----------+-------+
3. Memory
+-------------------+------+-------+------------+-----------+-------+
|     Site Type     | Used | Fixed | Prohibited | Available | Util% |
+-------------------+------+-------+------------+-----------+-------+
| Block RAM Tile    | 57.5 |     0 |          0 |       135 | 42.59 |
|   RAMB36/FIFO*    |   57 |     0 |          0 |       135 | 42.22 |
+-------------------+------+-------+------------+-----------+-------+
4. DSP
+-----------+------+-------+------------+-----------+-------+
| Site Type | Used | Fixed | Prohibited | Available | Util% |
+-----------+------+-------+------------+-----------+-------+
| DSPs      |    3 |     0 |          0 |       240 |  1.25 |
+-----------+------+-------+------------+-----------+-------+
"""

PLAN = """
| Stage | Block RAM (of 135) | DSP (of 240) | LUT (of 63,400) | 100 MHz timing |
|---|---|---|---|---|
| 2 | | | | |
| 3 | | | | |
"""


def run_tcl(script, properties=None, model_exists=True):
    """Run a Tcl script and return every Vivado command it calls."""
    calls = []
    tcl = tkinter.Tcl()

    def vivado(*words):
        calls.append(words)
        if words[0] == "get_property":
            return (properties or {}).get(words[1], "100%")
        return words[0]

    tcl.createcommand("vivado_command", vivado)
    tcl.eval("proc unknown {args} { return [vivado_command {*}$args] }")
    # leave the disk alone
    tcl.eval("rename file real_file; proc file {sub args} { if {$sub in {mkdir copy}} "
             "{ return [vivado_command file $sub {*}$args] }; "
             f"if {{$sub eq {{exists}}}} {{ return {int(model_exists)} }}; "
             "return [real_file $sub {*}$args] }")
    tcl.eval("proc open {args} { return [vivado_command open {*}$args] }")
    tcl.eval("proc close {args} {}; proc puts {args} { vivado_command puts {*}$args }")
    tcl.eval(f"source {{{(ROOT / 'vivado' / script).as_posix()}}}")
    return calls


class ScriptTest(unittest.TestCase):
    def test_project_has_all_sources_as_vhdl_2008_and_the_right_chip(self):
        calls = run_tcl("create_project.tcl")
        text = "\n".join(" ".join(c) for c in calls)
        for source in (ROOT / "rtl").glob("*.vhd"):
            self.assertIn(source.name, text)
        self.assertNotIn("tb_", text)
        self.assertIn("-part xc7a100tcsg324-1", text)
        self.assertIn("file_type VHDL 2008", text)
        self.assertIn("nexys_a7_100t.xdc", text)
        self.assertIn("top trixel_top", text)

    def test_project_starts_with_the_cube(self):
        text = "\n".join(" ".join(c) for c in run_tcl("create_project.tcl"))
        self.assertIn(f'generic MODEL="{(ROOT / "build/models/cube").as_posix()}"', text)

    def test_project_needs_the_model_files(self):
        with self.assertRaisesRegex(tkinter.TclError, "fpga.py"):
            run_tcl("create_project.tcl", model_exists=False)

    def test_build_makes_a_bitstream_and_all_reports(self):
        calls = run_tcl("build.tcl", {"SLACK": "1.25"})
        names = [c[0] for c in calls]
        text = "\n".join(" ".join(c) for c in calls)
        self.assertLess(names.index("create_project"), names.index("launch_runs"))
        for expected in ("write_bitstream", "utilization.rpt", "timing.rpt", "timing.txt",
                         "setup 1.25", "hold 1.25", "trixel.bit"):
            self.assertIn(expected, text)

    def test_build_stops_when_a_run_fails(self):
        with self.assertRaisesRegex(tkinter.TclError, "synth_1 failed"):
            run_tcl("build.tcl", {"PROGRESS": "40%"})

    def test_program_loads_the_bitstream(self):
        text = "\n".join(" ".join(c) for c in run_tcl("program.tcl"))
        self.assertIn("trixel.bit", text)
        self.assertIn("program_hw_devices", text)


class ModelTest(unittest.TestCase):
    def test_writes_every_model_as_memory_files(self):
        with tempfile.TemporaryDirectory() as folder:
            fpga.convert_models(Path(folder) / "models")
            names = sorted(path.name for path in (Path(folder) / "models").iterdir())
        self.assertEqual(names, ["cube_triangles.mem", "cube_vertices.mem",
                                 "star_triangles.mem", "star_vertices.mem"])


class ReportTest(unittest.TestCase):
    def test_reads_used_and_available(self):
        self.assertEqual(fpga.read_utilization(UTILIZATION),
                         {"bram": (57.5, 135), "dsp": (3, 240), "lut": (412, 63400)})

    def test_missing_row_is_an_error_not_a_zero(self):
        with self.assertRaisesRegex(ValueError, "DSPs"):
            fpga.read_utilization(UTILIZATION.replace("DSPs", "other"))

    def test_timing_passes_only_if_setup_and_hold_pass(self):
        self.assertEqual(fpga.timing_text(1.25, 0.05), "passes, 1.25 ns to spare")
        self.assertEqual(fpga.timing_text(0.0, 0.0), "passes, 0.00 ns to spare")
        self.assertEqual(fpga.timing_text(-0.4, 0.05), "FAILS, 0.40 ns too slow")
        self.assertEqual(fpga.timing_text(1.25, -0.1), "FAILS, hold time by 0.10 ns")

    def test_fills_in_only_the_row_of_the_stage(self):
        used = fpga.read_utilization(UTILIZATION)
        self.assertEqual(
            fpga.fill_in(PLAN, 2, used, "passes, 1.25 ns to spare"),
            PLAN.replace("| 2 | | | | |", "| 2 | 57.5 (43%) | 3 (1%) | 412 (1%) | passes, 1.25 ns to spare |"))

    def test_unknown_stage_is_an_error(self):
        with self.assertRaisesRegex(ValueError, "stage 9"):
            fpga.fill_in(PLAN, 9, fpga.read_utilization(UTILIZATION), "")


if __name__ == "__main__":
    unittest.main()
