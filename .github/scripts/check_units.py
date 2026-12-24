#!/usr/bin/env python3
"""Refuses a systemd unit that leaves the users' SSH and GPG keys open to its service.

Every [Service] block swizzin writes in a heredoc needs one of:
- $(unit_hide_keys <user>), from sources/functions/utils;
- ProtectHome=yes or ProtectHome=tmpfs;
- a "# keys-visible: <reason>" line, for a service that needs them or runs under an account of its own.
It does not see a unit written by printf, nor a package's unit an install copies and edits (Resilio Sync).
"""

import re
import subprocess
import sys

HIDDEN = re.compile(r"\$\((unit_hide_keys|fbq_unit_private) \S+\)|ProtectHome=(yes|true|tmpfs)$|# keys-visible: \S")
HEREDOC = re.compile(r"<<-?\s*(\\|['\"])?\w")
BLOCK_END = re.compile(r"\[\w+\]$|[A-Z]{2,}$")


def open_units(text: str) -> list[int]:
    """Returns the line of each [Service] block that starts a program without hiding the keys."""
    found = []
    lines = [line.strip() for line in text.split("\n")]
    literal = False
    for start, line in enumerate(lines):
        if heredoc := HEREDOC.search(line):
            literal = bool(heredoc.group(1))
        if line != "[Service]":
            continue
        block = []
        for body in lines[start + 1 :]:
            if BLOCK_END.match(body):
                break
            # a quoted heredoc writes the call itself, not what it prints
            if not (literal and body.startswith("$(")):
                block.append(body)
        if any(re.match(r"ExecStart\s*=\s*\S", body) for body in block) and not any(
            HIDDEN.match(body) for body in block
        ):
            found.append(start + 1)
    return found


def main() -> int:
    files = subprocess.run(
        ["git", "ls-files", "-z", "scripts", "sources", "setup.sh"], capture_output=True, text=True, check=True
    ).stdout.split("\0")
    bad = 0
    for path in filter(None, files):
        try:
            with open(path, encoding="utf-8") as file:
                text = file.read()
        except (UnicodeDecodeError, FileNotFoundError):
            continue
        for line in open_units(text):
            bad += 1
            print(f"{path}:{line}: this service can read the user's ~/.ssh and ~/.gnupg: add $(unit_hide_keys <user>),")
            print('    or a "# keys-visible: <reason>" line under [Service] when it has to')
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
