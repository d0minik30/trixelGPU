"""Checks the pin file against the ports of the top level, without Vivado."""
import re
import unittest
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def top_level_ports():
    text = (ROOT / "rtl/trixel_top.vhd").read_text(encoding="utf-8")
    text = re.sub(r"--.*", "", text)
    ports = text[text.index("port ("):text.index("end entity")]
    names = []
    for name, vector in re.findall(r"(\w+)\s*:\s*(?:in|out)\s+std_logic(_vector\([^)]*\))?", ports):
        if vector:
            high, low = map(int, re.findall(r"\d+", vector))
            names += [f"{name}[{i}]" for i in range(low, high + 1)]
        else:
            names.append(name)
    return names


class ConstraintsTest(unittest.TestCase):
    def setUp(self):
        text = (ROOT / "constraints/nexys_a7_100t.xdc").read_text(encoding="utf-8")
        self.text = re.sub(r"(?m)^\s*#.*$", "", text)
        self.pins = re.findall(r"PACKAGE_PIN\s+(\w+)\s+IOSTANDARD\s+LVCMOS33\s*\}\s*"
                               r"\[get_ports\s+\{\s*(\S+)\s*\}\]", self.text)

    def test_every_port_has_exactly_one_pin(self):
        self.assertEqual(sorted(port for _, port in self.pins), sorted(top_level_ports()))

    def test_no_pin_is_used_twice(self):
        self.assertEqual([p for p, n in Counter(p for p, _ in self.pins).items() if n > 1], [])

    def test_clock_is_100_mhz(self):
        self.assertRegex(self.text, r"create_clock .*-period 10\.0+ .*CLK100MHZ")


if __name__ == "__main__":
    unittest.main()
