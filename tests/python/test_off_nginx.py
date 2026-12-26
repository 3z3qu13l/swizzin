"""box remove nginx knows what to do with each app behind nginx: python3 -m unittest discover -s tests/python"""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
REMOVE = (ROOT / "scripts/remove/nginx.sh").read_text(encoding="utf-8")
# removed with nginx, which they cannot run without
GONE = {"librespeed", "organizr", "rutorrent"}


def behind_nginx() -> set[str]:
    """The apps box install nginx gives an nginx config to."""
    return {path.stem for path in (ROOT / "scripts/nginx").glob("*.sh")}


def off_nginx() -> dict[str, list[str]]:
    """The files that define <app>_off_nginx, as scripts/remove/nginx.sh looks for them."""
    found: dict[str, list[str]] = {}
    for file in sorted((ROOT / "sources/functions").iterdir()):
        for app in re.findall(r"^function (\w+)_off_nginx\(\)", file.read_text(encoding="utf-8"), re.MULTILINE):
            found.setdefault(app, []).append(file.name)
    return found


def array(name: str) -> set[str]:
    """The apps in a bash array of scripts/remove/nginx.sh: its keys, or its words. Empty without it."""
    match = re.search(rf"^(?:declare -A )?{name}=\((.*?)\)$", REMOVE, re.MULTILINE | re.DOTALL)
    if not match:
        return set()
    return set(re.findall(r"\[(\w+)\]=", match[1])) or set(match[1].split())


class OffNginx(unittest.TestCase):
    def test_each_app_once(self) -> None:
        cases = [set(off_nginx()) | array("not_moved"), array("nginx_only"), GONE]
        self.assertTrue(array("nginx_only"))
        for app in sorted(behind_nginx().union(*cases)):
            with self.subTest(app):
                self.assertIn(app, behind_nginx())
                self.assertEqual(sum(app in case for case in cases), 1)

    def test_one_file_each(self) -> None:
        self.assertEqual({app: files for app, files in off_nginx().items() if len(files) > 1}, {})


if __name__ == "__main__":
    unittest.main()
