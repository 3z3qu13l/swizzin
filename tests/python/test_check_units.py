"""Tests of .github/scripts/check_units.py: python3 -m unittest discover -s tests/python"""

import importlib.util
import unittest
from pathlib import Path

SOURCE = Path(__file__).resolve().parents[2] / ".github" / "scripts" / "check_units.py"
spec = importlib.util.spec_from_file_location("check_units", SOURCE)
assert spec and spec.loader
check_units = importlib.util.module_from_spec(spec)
spec.loader.exec_module(check_units)


def unit(*settings: str) -> str:
    return "\n\t".join(["cat > x <<- SERV", "[Unit]", "[Service]", "ExecStart=/usr/bin/app", *settings, "SERV"])


class OpenUnits(unittest.TestCase):
    def test_refused(self) -> None:
        for settings in (["NoNewPrivileges=yes"], ["ProtectHome=read-only"], ["# keys-visible:"], ["#ProtectHome=yes"]):
            with self.subTest(settings):
                self.assertEqual(check_units.open_units(unit(*settings)), [3])

    def test_accepted(self) -> None:
        for setting in ('$(unit_hide_keys "$user")', "$(unit_hide_keys %i)", "ProtectHome=yes", "# keys-visible: why"):
            with self.subTest(setting):
                self.assertEqual(check_units.open_units(unit(setting)), [])

    def test_quoted_heredoc(self) -> None:
        text = unit("$(unit_hide_keys %i)")
        for quoted in ("'SERV'", '"SERV"', "\\SERV"):
            with self.subTest(quoted):
                self.assertEqual(check_units.open_units(text.replace("<<- SERV", "<<- " + quoted)), [3])

    def test_each_block_counts(self) -> None:
        self.assertEqual(check_units.open_units(unit("ProtectHome=yes") + "\n" + unit()), [9])

    def test_drop_in_without_a_program(self) -> None:
        self.assertEqual(check_units.open_units("[Service]\nRestart=always\nEOF"), [])


if __name__ == "__main__":
    unittest.main()
