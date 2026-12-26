#!/usr/bin/env python3
"""Puts the settings swizzin imposes back into a config file an app kept from an earlier install, everything else left
as it is.

Usage: swizconf.py [+]<key>... reads the kept file on stdin and swizzin's fresh one in the SWIZ_TEMPLATE environment
variable, and prints the kept file where each <key> is as in the template: replaced where it is, added when missing,
deleted when the template has none; a +<key> is only added when missing. Two formats, told apart by the template's
first character: XML, one element per key under the root; else lines "key = value" or "key: value", each in the
[section] the template has it in. Exits 1, printing nothing, when a key has no place in the kept file, or one that
cannot be told for sure (written twice, in another case or at another depth). Standard library only.
"""

import os
import re
import sys


def _section(line: str) -> str | None:
    """The name of a [section] line; None for any other line."""
    m = re.fullmatch(r"\[([^\[\]]+)\]\s*(?:[#;].*)?", line.strip())
    return m.group(1) if m else None


def _find(lines: list[str], key: str, section: str | None = None, everywhere: bool = True) -> tuple[int, str] | None:
    """The index of the key's first line and the section it is in ("" above them all), in <section> only unless
    <everywhere>."""
    current = ""
    for i, line in enumerate(lines):
        if (name := _section(line)) is not None:
            current = name
        elif re.match(rf"\s*{re.escape(key)}\s*[=:]", line) and (everywhere or current == section):
            return i, current
    return None


def _in_section(lines: list[str], section: str) -> list[str]:
    """The lines of <section> ("" above them all), its header left out."""
    current = ""
    inside = []
    for line in lines:
        if (name := _section(line)) is not None:
            current = name
        elif current == section:
            inside.append(line)
    return inside


def _indent(line: str) -> int:
    return len(line) - len(line.lstrip())


def merge_lines(kept: str, template: str, keys: list[str]) -> str:
    old, new = kept.splitlines(), template.splitlines()
    for key in keys:
        key, optional = key.removeprefix("+"), key.startswith("+")
        wanted = _find(new, key)
        if wanted is None:
            while (found := _find(old, key)) is not None:
                del old[found[0]]
            continue
        line, section = new[wanted[0]], wanted[1]
        found = _find(old, key, section, everywhere=False)
        nested = line[:1].isspace()
        same = [text for text in _in_section(old, section) if re.match(rf"\s*{re.escape(key)}\s*[=:]", text, re.I)]
        if len(same) > 1 or (same and found is None) or (nested and same and _indent(same[0]) != _indent(line)):
            raise ValueError(f"{key} is not where swizzin writes it in the kept file")
        if found is not None:
            if not optional:
                old[found[0]] = line
        elif nested:
            # nested (YAML): its place depends on the lines around it
            raise ValueError(f"no {key} in the kept file")
        elif not section:
            old.insert(0, line)
        else:
            heads = [i for i, text in enumerate(old) if _section(text) == section]
            if not heads:
                old += [f"[{section}]"]
                heads = [len(old) - 1]
            old.insert(heads[0] + 1, line)
    return "\n".join(old)


def merge_xml(kept: str, template: str, keys: list[str]) -> str:
    root = re.search(r"</\w+>\s*\Z", template)
    end = re.search(re.escape(root.group(0).strip()) + r"\s*\Z", kept) if root else None
    if end is None:
        raise ValueError("no closing tag at the end of the kept file")
    body, tail = kept[: end.start()].rstrip(), kept[end.start() :].rstrip()
    for key in keys:
        key, optional = key.removeprefix("+"), key.startswith("+")
        element = re.compile(rf"\s*<{re.escape(key)}(?:\s*/>|>.*?</{re.escape(key)}>)", re.S)
        if optional and element.search(body):
            continue
        body = element.sub("", body)
        if wanted := element.search(template):
            body += "\n  " + wanted.group(0).strip()
    return f"{body}\n{tail}"


def merge(kept: str, template: str, keys: list[str]) -> str:
    return (merge_xml if template.lstrip().startswith("<") else merge_lines)(kept, template, keys)


def main(argv: list[str]) -> None:
    if not argv or not os.environ.get("SWIZ_TEMPLATE"):
        sys.exit("usage: SWIZ_TEMPLATE=<fresh config> swizconf.py <key>... < <kept config>")
    try:
        print(merge(sys.stdin.read(), os.environ["SWIZ_TEMPLATE"], argv))
    except ValueError as error:
        sys.exit(f"swizconf.py: {error}")


if __name__ == "__main__":
    main(sys.argv[1:])
