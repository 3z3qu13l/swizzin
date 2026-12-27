#!/usr/bin/env python3
"""Reads values from an XML document on stdin: the config.xml of the *arr apps, Plex's Preferences.xml, Jellyfin's
network.xml, a plex.tv answer.

Usage: swizxml.py <tag> prints the text of the first <tag> element, swizxml.py @<name> the <name> attribute of the root
element; entities (&amp;...) decoded. Prints nothing and exits 1 when there is none, or when the document is not XML.
With several queries, prints one line for each, in their order, empty when there is none; a value of several lines is
joined into one. Exits 1 when it found none of them.
Run with xml_value (sources/functions/swizpy). Standard library only: expat loads no external entity.
"""

import sys
import xml.etree.ElementTree as ET


def xml_value(document: str, query: str) -> str | None:
    """The text of the first <query> element, or the attribute of the root element when query is @<name>. None when
    there is none, or when the document is not XML."""
    try:
        root = ET.fromstring(document)
    except ET.ParseError:
        return None
    if query.startswith("@"):
        return root.get(query[1:])
    # iter: the root first, then its descendants in document order; a tag, never a path expression
    element = next(root.iter(query), None)
    if element is None:
        return None
    return element.text or ""


def main(argv: list[str]) -> None:
    if not argv or any(query in ("", "@") for query in argv):
        sys.exit("usage: swizxml.py <tag>|@<attribute>... < document")
    document = sys.stdin.read()
    values = [xml_value(document, query) for query in argv]
    if len(argv) == 1 and values[0] is not None:
        print(values[0])
    elif len(argv) > 1:
        for value in values:
            print(" ".join((value or "").splitlines()))
    if all(value is None for value in values):
        sys.exit(1)


if __name__ == "__main__":
    main(sys.argv[1:])
