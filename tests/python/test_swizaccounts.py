"""Tests of sources/python/swizaccounts.py: python3 -m unittest discover -s tests/python"""

import importlib.util
import io
import sqlite3
import tempfile
import unittest
from pathlib import Path
from unittest import mock

SOURCE = Path(__file__).resolve().parents[2] / "sources" / "python" / "swizaccounts.py"
spec = importlib.util.spec_from_file_location("swizaccounts", SOURCE)
assert spec and spec.loader
swizaccounts = importlib.util.module_from_spec(spec)
spec.loader.exec_module(swizaccounts)


class AccountsTest(unittest.TestCase):
    def setUp(self) -> None:
        self.dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.dir.cleanup)

    def database(self, table: str, names: list[str]) -> str:
        path = str(Path(self.dir.name) / "app.db")
        connection = sqlite3.connect(path)
        connection.execute(f"CREATE TABLE {table} (id INTEGER PRIMARY KEY, username TEXT, password TEXT)")
        connection.executemany(f"INSERT INTO {table} (username, password) VALUES (?, ?)", [(n, "hash") for n in names])
        connection.commit()
        connection.close()
        return path

    def run_main(self, argv: list[str]) -> str:
        with mock.patch("sys.stdout", new_callable=io.StringIO) as out:
            swizaccounts.main(argv)
        return out.getvalue()

    def test_autobrr_users(self) -> None:
        path = self.database("users", ["user1", "other"])
        self.assertEqual(self.run_main(["autobrr", path]), "user1\nother\n")

    def test_qui_user(self) -> None:
        path = self.database("user", ["user1"])
        self.assertEqual(self.run_main(["qui", path]), "user1\n")

    def test_opened_read_only(self) -> None:
        # opened for writing, SQLite would make the missing file
        path = Path(self.dir.name) / "missing.db"
        with self.assertRaises(SystemExit):
            swizaccounts.main(["qui", str(path)])
        self.assertFalse(path.exists())

    def test_missing_database_or_table(self) -> None:
        with self.assertRaises(SystemExit) as raised:
            swizaccounts.main(["qui", str(Path(self.dir.name) / "missing.db")])
        self.assertNotEqual(raised.exception.code, 0)
        path = self.database("users", ["user1"])
        with self.assertRaises(SystemExit) as raised:
            swizaccounts.main(["qui", path])
        self.assertNotEqual(raised.exception.code, 0)

    def test_usage(self) -> None:
        for argv in ([], ["other", "x.db"], ["qui"]):
            with self.assertRaises(SystemExit) as raised:
                swizaccounts.main(argv)
            self.assertIsInstance(raised.exception.code, str)


if __name__ == "__main__":
    unittest.main()
