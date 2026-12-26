"""Every script reads the helper files whose functions it calls: python3 -m unittest discover -s tests/python"""

import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HELPERS = {path.name: path.read_text(encoding="utf-8") for path in (ROOT / "sources/functions").iterdir()}
DEFINED = {
    name: set(re.findall(r"^(?:function )?([\w-]+)\(\) [({]", text, re.MULTILINE)) for name, text in HELPERS.items()
}
# globals.sh gives these to every script box runs
EXPORTED = {name for text in HELPERS.values() for name in re.findall(r"^export -f ([\w-]+)", text, re.MULTILINE)}
# where a command starts, the helpers that run the command they are given included
START = r"(?:^|[;&|({!`]|\$\(|\b(?:then|do|else|if|while_stopped|nginx_edit_confs)\b)\s*"


def read_files(text: str) -> set[str]:
    """The helper files a script reads, and those they read."""
    found: set[str] = set()
    todo = re.findall(r"\. /etc/swizzin/sources/functions/([\w-]+)", text)
    while todo:
        name = todo.pop()
        if name in HELPERS and name not in found:
            found.add(name)
            todo += re.findall(r"\. /etc/swizzin/sources/functions/([\w-]+)", HELPERS[name])
    return found


def missing(text: str) -> set[str]:
    """The helper functions a script calls without the file that defines them."""
    known = EXPORTED | set(re.findall(r"^\s*(?:function )?([\w-]+)\(\)", text, re.MULTILINE))
    known |= set().union(*(DEFINED[name] for name in read_files(text)))
    if "/sources/globals.sh" in text:
        known |= set().union(*(DEFINED[name] for name in read_files((ROOT / "sources/globals.sh").read_text())))
    code = re.sub(r"<<-?\s*'?(\w+)'?.*?^\s*\1$", "", text, flags=re.DOTALL | re.MULTILINE)
    code = re.sub(r"(^|\s)#.*", "", code)
    names = (set().union(*DEFINED.values()) - known) & set(re.findall(r"[\w-]+", code))
    return {name for name in names if re.search(START + re.escape(name) + r"(?=[\s;)]|$)", code, re.MULTILINE)}


class Sourced(unittest.TestCase):
    def test_scripts(self) -> None:
        scripts = [path for path in (ROOT / "scripts").rglob("*") if path.is_file()] + [ROOT / "setup.sh"]
        self.assertGreater(len(scripts), 100)
        for path in scripts:
            with self.subTest(path.relative_to(ROOT).as_posix()):
                self.assertEqual(missing(path.read_text(encoding="utf-8", errors="replace")), set())

    def test_finds_one(self) -> None:
        self.assertEqual(missing("f2b_jail_remove /etc/x\n"), {"f2b_jail_remove"})
        self.assertEqual(missing(". /etc/swizzin/sources/functions/fail2ban\nf2b_jail_remove /etc/x\n"), set())


if __name__ == "__main__":
    unittest.main()
