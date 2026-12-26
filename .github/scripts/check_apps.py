#!/usr/bin/env python3
"""Refuses an app that lacks a protection the others have, unless its script says why.

Each check goes through every app, not only the ones a change touches: a fix made for one app and forgotten for its
neighbours shows here. A script that needs an exception says so on a comment line of its own, "# <marker>: <reason>":
- no-rollback: scripts/upgrade/<app>.sh puts the old release back when the new one does not answer (release_swap);
- no-login-limit: an app nginx serves without the site password limits the tries on its own (nginx_login_limit, or
  check_login_limit or check_refused_banned in its box test);
- settings-kept: scripts/install/<app>.sh writes a settings file box remove may have kept (_keep_user_conf,
  _keep_user_copy);
- apt-repo: a third-party apt repository goes through apt_repo_add.
And, with no exception: root never changes owners with find -exec chown {} +, only with -execdir.

The repository is public: a hole still open is fixed or told to the maintainer, never explained in a marker.
It follows the functions of sources/functions a script calls, by name. It does not see which location of an nginx conf
a limit covers, nor whether a rollback works: box test and the tests on a server do.
"""

import re
import sys
from pathlib import Path

FUNCTION = re.compile(r"(?:function )?([A-Za-z_]\w*) ?\(\) *[{(](.*)")
AFTER = re.compile(r"$|#|export |function |[A-Za-z_]\w* ?\(\)")
HEREDOC = re.compile(r"<<-?\s*['\"\\]?(\w+)")
SETTINGS = re.compile(r"\b(?:_write_user_file|tee|cat)\b[^\n|]*\.(?:conf|json|ya?ml|ini|toml|js)\b[^\n]*<<")
OWNERS = re.compile(r"-exec (?:chown|chgrp)\b[^;]*\{\} \+")
REPOSITORY = re.compile(
    r"add-apt-repository\b(?!.*--remove)[^\n]*\bppa:"
    r"|(?:>|\btee\b|\bcurl -\S*o|\bwget -O)[^\n]*/etc/apt/sources\.list\.d/"
)

ROLLBACK = {"release_swap", "release_restore"}
LIMIT = {"nginx_login_limit"}
LIMIT_TESTED = {"check_login_limit", "check_refused_banned"}
KEPT = {"_keep_user_conf", "_keep_user_copy"}


def code(text: str) -> str:
    """The text without its comment lines."""
    return "\n".join(line for line in text.split("\n") if not line.lstrip().startswith("#"))


def functions(text: str) -> dict[str, str]:
    """The body of each function the text defines: to the brace or parenthesis that starts a line, out of a heredoc, and
    out of a quoted text, which goes on right after it."""
    found: dict[str, str] = {}
    name = end = ""
    lines = text.split("\n")
    for line, following in zip(lines, [*lines[1:], ""], strict=True):
        if name:
            if end:
                end = "" if line.strip() == end else end
            elif line[:1] in ("}", ")") and AFTER.match(following):
                name = ""
                continue
            elif heredoc := HEREDOC.search(line):
                end = heredoc[1]
            found[name] += line + "\n"
        elif match := FUNCTION.match(line):
            found[match[1]] = match[2] + "\n"
            name = "" if match[2].rstrip().endswith(("}", ")")) else match[1]
    return found


def excused(text: str, marker: str) -> bool:
    return re.search(rf"^\s*# {marker}: \S.{{9,}}", text, re.M) is not None


class Tree:
    """The scripts of a checkout and the functions they call."""

    def __init__(self, root: Path) -> None:
        self.root = root
        self.functions: dict[str, str] = {}
        for path in sorted((root / "sources/functions").glob("*")):
            if path.is_file():
                for name, body in functions(self.read(path)).items():
                    self.functions[name] = code(body)

    @staticmethod
    def read(path: Path) -> str:
        return path.read_text(encoding="utf-8") if path.is_file() else ""

    def script(self, folder: str, app: str) -> str:
        return self.read(self.root / "scripts" / folder / f"{app}.sh")

    def apps(self, folder: str) -> list[str]:
        return sorted(path.stem for path in (self.root / "scripts" / folder).glob("*.sh"))

    def calls(self, text: str) -> set[str]:
        """Names the shared functions the text calls, and those they call."""
        found: set[str] = set()
        todo = [code(text)]
        while todo:
            for word in set(re.findall(r"[A-Za-z_]\w*", todo.pop())):
                if word in self.functions and word not in found:
                    found.add(word)
                    todo.append(self.functions[word])
        return found


def rollbacks(tree: Tree) -> list[str]:
    def upgrade(app: str) -> str:
        # upgrade_release calls <app>_download_latest, a name it builds
        text = tree.script("upgrade", app)
        return f"{text}\n{app}_download_latest\n" if "upgrade_release" in code(text) else text

    return [
        f"scripts/upgrade/{app}.sh: nothing puts the old release back when the new one fails: use release_swap,"
        ' or say why on a "# no-rollback: <reason>" line'
        for app in tree.apps("upgrade")
        if not tree.calls(text := upgrade(app)) & ROLLBACK and not excused(text, "no-rollback")
    ]


def login_limits(tree: Tree) -> list[str]:
    found = []
    for app in tree.apps("nginx"):
        text = tree.script("nginx", app)
        calls = tree.calls(text)
        conf = code(text) + "".join(tree.functions[name] for name in calls if "nginx" in name)
        behind_site_password = 'auth_basic "' in re.sub(r"auth_basic +", "auth_basic ", conf)
        if behind_site_password and "auth_basic off" not in conf:
            continue
        tested = set(re.findall(r"\w+", code(tree.script("tests", app)))) & LIMIT_TESTED
        if not calls & LIMIT and not tested and not excused(text, "no-login-limit"):
            found.append(
                f"scripts/nginx/{app}.sh: a path without the site password has no limit on the tries: add"
                " nginx_login_limit, or a check_refused_banned in its box test when fail2ban counts them,"
                ' or say why none is needed on a "# no-login-limit: <reason>" line'
            )
    return found


def kept_settings(tree: Tree) -> list[str]:
    found = []
    for app in tree.apps("install"):
        text, remove = tree.script("install", app), tree.script("remove", app)
        asks = re.search(r"\bask_purge\b", remove) or "ask_purge" in tree.calls(remove)
        if asks and SETTINGS.search(text) and not tree.calls(text) & KEPT and not excused(text, "settings-kept"):
            found.append(
                f"scripts/install/{app}.sh: writes a settings file over the one box remove kept: use _keep_user_conf or"
                ' _keep_user_copy, or say what keeps them on a "# settings-kept: <reason>" line'
            )
    return found


def lines(tree: Tree, pattern: re.Pattern[str], skip: str, marker: str, message: str) -> list[str]:
    found = []
    paths = [*tree.root.glob("scripts/**/*"), *tree.root.glob("sources/functions/*"), tree.root / "setup.sh"]
    for path in sorted(path for path in paths if path.is_file()):
        name = path.relative_to(tree.root).as_posix()
        if name == skip:
            continue
        text = tree.read(path)
        if marker and excused(text, marker):
            continue
        for number, line in enumerate(text.split("\n"), 1):
            if pattern.search(line) and not line.lstrip().startswith("#"):
                found.append(f"{name}:{number}: {message}")
    return found


def problems(root: Path) -> list[str]:
    tree = Tree(root)
    return [
        *rollbacks(tree),
        *login_limits(tree),
        *kept_settings(tree),
        *lines(
            tree,
            REPOSITORY,
            "sources/functions/apt",
            "apt-repo",
            'a third-party repository added without apt_repo_add: use it, or say why on a "# apt-repo: <reason>" line',
        ),
        *lines(
            tree,
            OWNERS,
            "",
            "",
            "a process inside the tree can swap a folder for a link before chown runs: find -execdir",
        ),
    ]


def main() -> int:
    found = problems(Path())
    print("\n".join(found))
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
