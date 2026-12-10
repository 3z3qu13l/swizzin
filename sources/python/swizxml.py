#!/usr/bin/env python3
"""Reads one value from an XML document on stdin: the config.xml of the *arr apps, Plex's Preferences.xml, Jellyfin's
network.xml, a plex.tv answer.

Usage: swizxml.py <tag> prints the text of the first <tag> element, swizxml.py @<name> the <name> attribute of the root
element; entities (&amp;...) decoded. Prints nothing and exits 1 when there is none, or when the document is not XML.
Run with xml_value (sources/functions/swizpy). Standard library only: expat loads no external entity.
"""

from __future__ import annotations

import sys
import xml.etree.ElementTree as ET


def xml_value(document: str, query: str) -> str | None:
    """The text of the first <query> element, or the attribute of the root element when query is @<name>. None when
    there is none, or when the document is not XML."""
    try:
        root = ET.fromstring(document)
    except ET.ParseError:
        return None
    if query.startswith('@'):
        return root.get(query[1:])
    # iter: the root first, then its descendants in document order; a tag, never a path expression
    element = next(root.iter(query), None)
    if element is None:
        return None
    return element.text or ''


def main(argv: list[str]) -> None:
    if len(argv) != 1 or argv[0] in ('', '@'):
        sys.exit('usage: swizxml.py <tag>|@<attribute> < document')
    value = xml_value(sys.stdin.read(), argv[0])
    if value is None:
        sys.exit(1)
    print(value)


if __name__ == '__main__':
    main(sys.argv[1:])
