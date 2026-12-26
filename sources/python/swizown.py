#!/usr/bin/env python3
"""Gives a folder and all it holds to root: owner root:root, folders 755, files 644, or 755 when one could be executed.

Usage: swizown.py <folder>. Run with root_own_tree (sources/functions/utils). Exits 1 at the first entry it cannot
change.
Safe while a process of the former owner still has a folder of the tree open: each folder is taken from them before its
content is listed, everything is reached through the descriptor of its folder, never by path, and no link is followed.
"""

import os
import stat
import sys


def own(folder: int, mode: int) -> None:
    """Gives the folder open as this descriptor to root, with that mode, then what it holds."""
    os.fchown(folder, 0, 0)
    os.fchmod(folder, mode)
    # listed only now: the former owner can no longer add, rename or replace an entry
    for name in os.listdir(folder):
        os.chown(name, 0, 0, dir_fd=folder, follow_symlinks=False)
        kind = os.stat(name, dir_fd=folder, follow_symlinks=False).st_mode
        if not (stat.S_ISDIR(kind) or stat.S_ISREG(kind)):
            continue
        entry = os.open(name, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK, dir_fd=folder)
        try:
            kind = os.fstat(entry).st_mode
            if stat.S_ISDIR(kind):
                own(entry, 0o755)
            elif stat.S_ISREG(kind):
                os.fchmod(entry, 0o755 if kind & 0o111 else 0o644)
        finally:
            os.close(entry)


def main(argv: list[str]) -> None:
    if len(argv) != 1:
        sys.exit("usage: swizown.py <folder>")
    try:
        top = os.open(argv[0], os.O_RDONLY | os.O_DIRECTORY)
        # closed to everyone else until the end: no new process can enter the tree
        own(top, 0o700)
        os.fchmod(top, 0o755)
    except (OSError, RecursionError) as error:
        sys.exit(f"{argv[0]}: {error}")


if __name__ == "__main__":
    main(sys.argv[1:])
