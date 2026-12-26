"""box chpasswd and docs/test-matrix.md name the same apps: python3 -m unittest discover -s tests/python"""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def marked_apps() -> set[str]:
    """The apps box chpasswd changes, or warns about, according to the matrix."""
    rows = [
        [cell.strip() for cell in line.split("|")]
        for line in (ROOT / "docs/test-matrix.md").read_text(encoding="utf-8").splitlines()
        if line.startswith("| ")
    ]
    column = next(row.index("chpasswd") for row in rows if "chpasswd" in row and row[1] == "App")
    return {
        row[1] for row in rows if (ROOT / f"scripts/install/{row[1]}.sh").exists() and len(row) > column and row[column]
    }


def app_functions() -> dict[str, list[str]]:
    """The files that define <app>_chpasswd, as box looks for them."""
    found: dict[str, list[str]] = {}
    for file in sorted((ROOT / "sources/functions").iterdir()):
        for app in re.findall(r"^function (\w+)_chpasswd\(\)", file.read_text(encoding="utf-8"), re.MULTILINE):
            if (ROOT / f"scripts/install/{app}.sh").exists():
                found.setdefault(app, []).append(file.name)
    return found


class Chpasswd(unittest.TestCase):
    def test_same_apps(self) -> None:
        self.assertTrue(marked_apps())
        self.assertEqual(marked_apps(), set(app_functions()))

    def test_one_file_each(self) -> None:
        self.assertEqual({app: files for app, files in app_functions().items() if len(files) > 1}, {})


if __name__ == "__main__":
    unittest.main()
