#!/usr/bin/env python3
"""Refuses a change that adds copied blocks: counts the lines of shell that sit in a block of 8 found elsewhere too.

Comments, blank lines and indentation do not count, nor do the lines that only load a shared file. The count may go
down, never up: a change that lowers it lowers LIMIT too, so the next one cannot use the room. The blocks to look at
first are listed, the longest ones on top.
"""

import re
import sys
from collections import defaultdict
from pathlib import Path

BLOCK = 8
LIMIT = 22
SKIPPED = re.compile(r"#|\. /etc/swizzin/|$")

Line = tuple[int, str]


def content(text: str) -> list[Line]:
    """The lines that count, with their number."""
    stripped = ((number, " ".join(line.split())) for number, line in enumerate(text.split("\n"), 1))
    return [(number, line) for number, line in stripped if not SKIPPED.match(line)]


def copies(files: dict[str, str]) -> tuple[int, list[str]]:
    """Returns how many lines are in a copied block, and each block with the places that hold it."""
    lines = {name: content(text) for name, text in files.items()}
    places = defaultdict(list)
    for name, kept in lines.items():
        for start in range(len(kept) - BLOCK + 1):
            places[tuple(line for _, line in kept[start : start + BLOCK])].append((name, start))
    copied: dict[str, set[int]] = defaultdict(set)
    twins: dict[str, dict[int, set[str]]] = defaultdict(lambda: defaultdict(set))
    for held in places.values():
        if len(held) < 2:
            continue
        for name, start in held:
            others = {other for other, at in held if (other, at) != (name, start)}
            for index in range(start, start + BLOCK):
                copied[name].add(index)
                twins[name][index] |= others
    blocks = []
    for name, indexes in copied.items():
        run: list[int] = []
        for index in [*sorted(indexes), -1]:
            if run and index != run[-1] + 1:
                first, last = lines[name][run[0]][0], lines[name][run[-1]][0]
                others = sorted(set().union(*(twins[name][at] for at in run)))
                blocks.append((len(run), f"{name}:{first}-{last}: {len(run)} lines also in {', '.join(others)}"))
                run = []
            run.append(index)
    return sum(map(len, copied.values())), [text for _, text in sorted(blocks, reverse=True)]


def main() -> int:
    paths = [*Path("scripts").rglob("*"), *Path("sources/functions").glob("*"), Path("setup.sh")]
    files = {path.as_posix(): path.read_text(encoding="utf-8") for path in sorted(paths) if path.is_file()}
    count, blocks = copies(files)
    if count == LIMIT:
        return 0
    if count < LIMIT:
        print(f"{count} copied lines, below the limit of {LIMIT}: set LIMIT to {count} in {Path(__file__).name}")
        return 1
    print(f"{count} copied lines, {count - LIMIT} more than allowed: move the block to sources/functions and call it")
    print("\n".join(blocks[:20]))
    return 1


if __name__ == "__main__":
    sys.exit(main())
