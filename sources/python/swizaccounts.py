#!/usr/bin/env python3
"""Prints the account names of an app's own SQLite database, one per line, for box test (the instance of a per-user app
must hold its user's account only) and for the installs that use a kept database again.

Usage: swizaccounts.py autobrr|netronome|qui|shinkro <database> prints the username column of its users table (user for
qui), the database opened read-only. Exits 1 when it cannot be read. Run as the app's account (swizpy_code), the
database is theirs. Standard library only.
"""

import sqlite3
import sys
from pathlib import Path

TABLES = {"autobrr": "users", "netronome": "users", "qui": "user", "shinkro": "users"}


def usernames(database: str, table: str) -> list[str]:
    """The username column of the table, read-only; sqlite3.Error when the database or the table cannot be read."""
    connection = sqlite3.connect(Path(database).resolve().as_uri() + "?mode=ro", uri=True)
    try:
        # the table name comes from TABLES, never from the command line
        return [row[0] for row in connection.execute(f"SELECT username FROM {table}")]
    finally:
        connection.close()


def main(argv: list[str]) -> None:
    if len(argv) != 2 or argv[0] not in TABLES:
        sys.exit("usage: swizaccounts.py autobrr|netronome|qui|shinkro <database>")
    try:
        names = usernames(argv[1], TABLES[argv[0]])
    except sqlite3.Error as error:
        sys.exit(f"cannot read {argv[1]}: {error}")
    for name in names:
        print(name)


if __name__ == "__main__":
    main(sys.argv[1:])
