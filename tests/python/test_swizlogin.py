"""Tests of sources/python/swizlogin.py: python3 -m unittest discover -s tests/python"""

import base64
import hashlib
import importlib.util
import io
import json
import os
import sqlite3
import sys
import tempfile
import unittest
from pathlib import Path
from typing import Any
from unittest import mock

SOURCE = Path(__file__).resolve().parents[2] / "sources" / "python" / "swizlogin.py"
spec = importlib.util.spec_from_file_location("swizlogin", SOURCE)
assert spec and spec.loader
swizlogin = importlib.util.module_from_spec(spec)
spec.loader.exec_module(swizlogin)

SALT16 = bytes(range(16))


def pbkdf2_b64(algo: str, password: bytes, salt: bytes, rounds: int, length: int) -> str:
    return base64.b64encode(hashlib.pbkdf2_hmac(algo, password, salt, rounds, length)).decode()


class HashTest(unittest.TestCase):
    def test_deluge_web_hash_is_sha1_of_salt_then_password(self) -> None:
        self.assertEqual(swizlogin.deluge_web_hash(b"p4ss", "salt"), hashlib.sha1(b"saltp4ss").hexdigest())

    def test_deluge_host_id_is_40_hex(self) -> None:
        self.assertRegex(swizlogin.deluge_host_id(), r"^[0-9a-f]{40}$")
        self.assertEqual(swizlogin.deluge_host_id(1.5), hashlib.sha1(b"1.5").hexdigest())

    def test_qbittorrent_hash(self) -> None:
        salt, key = swizlogin.qbittorrent_hash(b"p4ss", SALT16).split(":")
        self.assertEqual(base64.b64decode(salt), SALT16)
        self.assertEqual(key, pbkdf2_b64("sha512", b"p4ss", SALT16, 100000, 64))

    def test_qbittorrent_hash_random_salt(self) -> None:
        self.assertNotEqual(swizlogin.qbittorrent_hash(b"p4ss"), swizlogin.qbittorrent_hash(b"p4ss"))

    def test_sportarr_hash_is_key_then_salt(self) -> None:
        key, salt = swizlogin.sportarr_hash(b"p4ss", SALT16).split(" ")
        self.assertEqual(base64.b64decode(salt), SALT16)
        self.assertEqual(key, pbkdf2_b64("sha512", b"p4ss", SALT16, 210000, 32))

    def test_tautulli_hash_checks_as_tautulli_does(self) -> None:
        # Tautulli's check_hash: the base64 salt, as text, is the PBKDF2 salt
        algo, digest, rounds, salt, key = swizlogin.tautulli_hash(b"p4ss", SALT16).split("$")
        self.assertEqual((algo, digest, rounds), ("PBKDF2", "sha256", "600000"))
        self.assertEqual(salt, base64.b64encode(SALT16).decode())
        self.assertEqual(key, pbkdf2_b64("sha256", b"p4ss", salt.encode(), 600000, 24))


class TmpDirTest(unittest.TestCase):
    def setUp(self) -> None:
        self._tmp = tempfile.TemporaryDirectory()
        self.dir = Path(self._tmp.name)

    def tearDown(self) -> None:
        self._tmp.cleanup()

    def rows(self, db: Path, query: str) -> list[Any]:
        con = sqlite3.connect(db)
        try:
            return con.execute(query).fetchall()
        finally:
            con.close()


class ServarrTest(TmpDirTest):
    def make_db(self, *names: str) -> Path:
        db = self.dir / "sonarr.db"
        con = sqlite3.connect(db)
        con.execute(
            "CREATE TABLE Users (Id INTEGER PRIMARY KEY, Identifier TEXT, Username TEXT, Password TEXT, "
            "Salt TEXT, Iterations INTEGER)"
        )
        for name in names:
            con.execute(
                "INSERT INTO Users (Identifier, Username, Password, Salt, Iterations) VALUES "
                "('id', ?, 'old', 'old', 1)",
                (name,),
            )
        con.commit()
        con.close()
        return db

    def test_missing_database(self) -> None:
        with self.assertRaises(SystemExit) as e:
            swizlogin.servarr_login(str(self.dir / "none.db"), "u", 10000, "set", b"p")
        self.assertIn("does not exist yet", str(e.exception.code))

    def test_no_users_table(self) -> None:
        db = self.dir / "empty.db"
        sqlite3.connect(db).close()
        with self.assertRaises(SystemExit) as e:
            swizlogin.servarr_login(str(db), "u", 10000, "set", b"p")
        self.assertIn("no Users table", str(e.exception.code))

    def test_set_replaces_every_login(self) -> None:
        db = self.make_db("alice", "bob")
        swizlogin.servarr_login(str(db), "Carol", 10000, "set", b"p4ss", SALT16)
        self.assertEqual(
            self.rows(db, "SELECT Username, Password, Salt, Iterations FROM Users"),
            [("carol", pbkdf2_b64("sha512", b"p4ss", SALT16, 10000, 32), base64.b64encode(SALT16).decode(), 10000)],
        )

    def test_own_changes_the_password(self) -> None:
        db = self.make_db("alice")
        swizlogin.servarr_login(str(db), "alice", 10000, "own", b"p4ss", SALT16)
        self.assertEqual(
            self.rows(db, "SELECT Username, Identifier, Password FROM Users"),
            [("alice", "id", pbkdf2_b64("sha512", b"p4ss", SALT16, 10000, 32))],
        )

    def test_own_adds_to_an_empty_table(self) -> None:
        db = self.make_db()
        swizlogin.servarr_login(str(db), "alice", 10000, "own", b"p4ss")
        self.assertEqual(self.rows(db, "SELECT Username FROM Users"), [("alice",)])

    def test_own_refuses_someone_elses_login(self) -> None:
        db = self.make_db("bob")
        with self.assertRaises(SystemExit) as e:
            swizlogin.servarr_login(str(db), "alice", 10000, "own", b"p4ss")
        self.assertIn("its login is bob", str(e.exception.code))
        self.assertEqual(self.rows(db, "SELECT Password FROM Users"), [("old",)])


class ListenarrTest(TmpDirTest):
    def make_db(self) -> Path:
        db = self.dir / "listenarr.db"
        con = sqlite3.connect(db)
        con.execute(
            "CREATE TABLE Users (Id INTEGER PRIMARY KEY, Username TEXT, PasswordHash TEXT, IsAdmin INTEGER, "
            "CreatedAt TEXT)"
        )
        con.execute("CREATE TABLE UserSessions (Username TEXT)")
        con.execute("INSERT INTO UserSessions VALUES ('alice'), ('bob')")
        con.commit()
        con.close()
        return db

    def test_creates_then_changes_and_logs_out(self) -> None:
        db = self.make_db()
        swizlogin.listenarr_login(str(db), "alice", b"one", SALT16)
        swizlogin.listenarr_login(str(db), "alice", b"two", SALT16)
        expected = base64.b64encode(SALT16).decode() + ":" + pbkdf2_b64("sha256", b"two", SALT16, 100000, 32)
        self.assertEqual(self.rows(db, "SELECT Username, PasswordHash, IsAdmin FROM Users"), [("alice", expected, 1)])
        self.assertEqual(self.rows(db, "SELECT Username FROM UserSessions"), [("bob",)])


class RequestrrTest(TmpDirTest):
    def test_from_template_then_existing(self) -> None:
        template = self.dir / "SettingsTemplate.json"
        conf = self.dir / "settings.json"
        # Requestrr's files start with a byte order mark
        template.write_text(
            "﻿" + json.dumps({"Authentication": {"Username": "", "Password": ""}, "Port": 4545}), encoding="utf-8"
        )
        swizlogin.requestrr_login(str(conf), str(template), "alice", b"p4ss", "key")
        settings = json.loads(conf.read_text(encoding="utf-8"))
        self.assertEqual(settings["Port"], 4545)
        self.assertEqual(
            settings["Authentication"],
            {
                "Username": "alice",
                "PrivateKey": "key",
                "Password": pbkdf2_b64("sha1", b"p4ss", b"key", 10000, 32),
            },
        )
        settings["Port"] = 1234
        conf.write_text(json.dumps(settings), encoding="utf-8")
        swizlogin.requestrr_login(str(conf), str(template), "bob", b"p4ss")
        settings = json.loads(conf.read_text(encoding="utf-8"))
        self.assertEqual((settings["Port"], settings["Authentication"]["Username"]), (1234, "bob"))
        self.assertEqual(sorted(os.listdir(self.dir)), ["SettingsTemplate.json", "settings.json"])


class ShinkroTest(TmpDirTest):
    def test_sets_the_hash_of_an_existing_login(self) -> None:
        db = self.dir / "shinkro.db"
        con = sqlite3.connect(db)
        con.execute("CREATE TABLE users (username TEXT, password TEXT, updated_at TEXT)")
        con.execute("INSERT INTO users VALUES ('alice', 'old', NULL)")
        con.commit()
        con.close()
        swizlogin.shinkro_login(str(db), "alice", "$argon2id$hash")
        self.assertEqual(self.rows(db, "SELECT password FROM users"), [("$argon2id$hash",)])
        with self.assertRaises(SystemExit) as e:
            swizlogin.shinkro_login(str(db), "bob", "$argon2id$hash")
        self.assertIn("no shinkro login bob", str(e.exception.code))


class CalibrewebStateTest(TmpDirTest):
    """calibreweb-admin-state prints default, changed or renamed, nothing when the check fails."""

    def setUp(self) -> None:
        super().setUp()
        security = mock.Mock(check_password_hash=lambda h, p: h == "hash:" + p)
        modules = {"werkzeug": mock.Mock(security=security), "werkzeug.security": security}
        patcher = mock.patch.dict(sys.modules, modules)
        patcher.start()
        self.addCleanup(patcher.stop)

    def state(self, db: Path) -> str:
        out = io.StringIO()
        with mock.patch.object(sys, "stdout", out):
            swizlogin.main(["calibreweb-admin-state", str(db)])
        return out.getvalue()

    def make_db(self, password: str, name: str = "admin") -> Path:
        db = self.dir / "app.db"
        con = sqlite3.connect(db)
        con.execute("CREATE TABLE user (name TEXT, password TEXT, role INTEGER)")
        con.execute("INSERT INTO user VALUES (?, ?, 479)", (name, password))
        con.execute("INSERT INTO user VALUES ('guest', 'hash:admin123', 32)")
        con.commit()
        con.close()
        return db

    def test_default_password(self) -> None:
        self.assertEqual(self.state(self.make_db("hash:admin123")), "default\n")

    def test_changed_password(self) -> None:
        self.assertEqual(self.state(self.make_db("hash:s3cret")), "changed\n")

    def test_renamed_admin(self) -> None:
        self.assertEqual(self.state(self.make_db("hash:s3cret", "boss")), "renamed\n")

    def test_renamed_admin_with_the_default_password(self) -> None:
        self.assertEqual(self.state(self.make_db("hash:admin123", "boss")), "default\n")

    def test_failed_check_prints_nothing(self) -> None:
        out = io.StringIO()
        with mock.patch.object(sys, "stdout", out), self.assertRaises(sqlite3.Error):
            swizlogin.main(["calibreweb-admin-state", str(self.dir / "missing.db")])
        self.assertEqual(out.getvalue(), "")


class CalibrewebChangeTest(TmpDirTest):
    """calibreweb-change-admin changes the admin's password only from the old one given."""

    def setUp(self) -> None:
        super().setUp()
        security = mock.Mock(
            check_password_hash=lambda h, p: h == "hash:" + p, generate_password_hash=lambda p: "hash:" + p
        )
        modules = {"werkzeug": mock.Mock(security=security), "werkzeug.security": security}
        patcher = mock.patch.dict(sys.modules, modules)
        patcher.start()
        self.addCleanup(patcher.stop)
        self.db = self.dir / "app.db"
        con = sqlite3.connect(self.db)
        con.execute("CREATE TABLE user (name TEXT, password TEXT)")
        con.execute("INSERT INTO user VALUES ('admin', 'hash:old'), ('bob', 'hash:old')")
        con.commit()
        con.close()

    def passwords(self) -> list[Any]:
        con = sqlite3.connect(self.db)
        try:
            return con.execute("SELECT name, password FROM user ORDER BY name").fetchall()
        finally:
            con.close()

    def change(self, stdin: bytes) -> None:
        with mock.patch.object(sys, "stdin", io.TextIOWrapper(io.BytesIO(stdin))):
            swizlogin.main(["calibreweb-change-admin", str(self.db)])

    def test_changes_from_the_old_password(self) -> None:
        self.change(b"old\0n\xc3\xa9w pass")
        self.assertEqual(self.passwords(), [("admin", "hash:n\u00e9w pass"), ("bob", "hash:old")])

    def test_other_password_left_alone(self) -> None:
        with self.assertRaises(SystemExit) as e:
            self.change(b"wrong\0new")
        self.assertIn("not the old one", str(e.exception.code))
        self.assertEqual(self.passwords(), [("admin", "hash:old"), ("bob", "hash:old")])


class CalibrewebSetAdminTest(TmpDirTest):
    """calibreweb-set-admin sets the admin's password, and the library folder when one is given."""

    def setUp(self) -> None:
        super().setUp()
        security = mock.Mock(generate_password_hash=lambda p: "hash:" + p)
        modules = {"werkzeug": mock.Mock(security=security), "werkzeug.security": security}
        patcher = mock.patch.dict(sys.modules, modules)
        patcher.start()
        self.addCleanup(patcher.stop)

    def make_db(self, *names: str) -> Path:
        db = self.dir / "app.db"
        con = sqlite3.connect(db)
        con.execute("CREATE TABLE user (name TEXT, password TEXT)")
        con.execute("CREATE TABLE settings (config_calibre_dir TEXT)")
        con.execute("INSERT INTO settings VALUES ('/old')")
        for name in names:
            con.execute("INSERT INTO user VALUES (?, 'old')", (name,))
        con.commit()
        con.close()
        return db

    def test_sets_the_admin_and_the_library(self) -> None:
        db = self.make_db("admin", "bob")
        swizlogin.calibreweb_set_admin(str(db), "/home/u/library", "n\u00e9w pass")
        self.assertEqual(
            self.rows(db, "SELECT name, password FROM user ORDER BY name"),
            [("admin", "hash:n\u00e9w pass"), ("bob", "old")],
        )
        self.assertEqual(self.rows(db, "SELECT config_calibre_dir FROM settings"), [("/home/u/library",)])

    def test_empty_library_left_as_it_is(self) -> None:
        db = self.make_db("admin")
        swizlogin.calibreweb_set_admin(str(db), "", "p4ss")
        self.assertEqual(self.rows(db, "SELECT config_calibre_dir FROM settings"), [("/old",)])

    def test_no_admin_changes_nothing(self) -> None:
        db = self.make_db("bob")
        with self.assertRaises(SystemExit) as e:
            swizlogin.calibreweb_set_admin(str(db), "/home/u/library", "p4ss")
        self.assertIn("no admin user", str(e.exception.code))
        self.assertEqual(self.rows(db, "SELECT config_calibre_dir FROM settings"), [("/old",)])


class FakeConfigObj(dict[str, Any]):
    """The part of configobj's ConfigObj that configobj_login uses, kept as JSON in the file."""

    def __init__(self, path: str, encoding: str) -> None:
        super().__init__(json.loads(Path(path).read_text(encoding=encoding)))
        self.path = path

    def write(self) -> None:
        Path(self.path).write_text(json.dumps(self), encoding="utf-8")


class ConfigobjTest(TmpDirTest):
    """configobj sets a ConfigObj login, refuses someone else's in "own" mode and encrypted passwords."""

    def setUp(self) -> None:
        super().setUp()
        patcher = mock.patch.dict(sys.modules, {"configobj": mock.Mock(ConfigObj=FakeConfigObj)})
        patcher.start()
        self.addCleanup(patcher.stop)
        self.ini = self.dir / "config.ini"

    def write(self, conf: dict[str, Any]) -> None:
        self.ini.write_text(json.dumps(conf), encoding="utf-8")

    def read(self) -> dict[str, Any]:
        conf: dict[str, Any] = json.loads(self.ini.read_text(encoding="utf-8"))
        return conf

    def login(self, user: str, mode: str, password: str = "p4ss") -> None:
        swizlogin.configobj_login(str(self.ini), "misc", "username", "password", user, mode, password)

    def test_missing_file(self) -> None:
        with self.assertRaises(SystemExit) as e:
            self.login("alice", "set")
        self.assertIn("does not exist yet", str(e.exception.code))

    def test_set_adds_the_section(self) -> None:
        self.write({"General": {"encryption_version": "0"}})
        self.login("alice", "set", 'a "quoted" p\u00e4ss')
        self.assertEqual(self.read()["misc"], {"username": "alice", "password": 'a "quoted" p\u00e4ss'})

    def test_set_replaces_someone_elses_login(self) -> None:
        self.write({"misc": {"username": "bob", "password": "old", "port": "8080"}})
        self.login("alice", "set")
        self.assertEqual(self.read()["misc"], {"username": "alice", "password": "p4ss", "port": "8080"})

    def test_own_changes_the_password(self) -> None:
        self.write({"misc": {"username": "alice", "password": "old"}})
        self.login("alice", "own")
        self.assertEqual(self.read()["misc"], {"username": "alice", "password": "p4ss"})

    def test_own_refuses_someone_elses_login(self) -> None:
        self.write({"misc": {"username": "bob", "password": "old"}})
        with self.assertRaises(SystemExit) as e:
            self.login("alice", "own")
        self.assertIn("its login is not alice", str(e.exception.code))
        self.assertEqual(self.read()["misc"], {"username": "bob", "password": "old"})

    def test_own_refuses_an_empty_login(self) -> None:
        self.write({})
        with self.assertRaises(SystemExit):
            self.login("alice", "own")
        self.assertEqual(self.read(), {})

    def test_encrypted_passwords_left_alone(self) -> None:
        self.write({"General": {"encryption_version": 2}, "misc": {"username": "alice", "password": "old"}})
        with self.assertRaises(SystemExit) as e:
            self.login("alice", "set")
        self.assertIn("encryption_version", str(e.exception.code))
        self.assertEqual(self.read()["misc"], {"username": "alice", "password": "old"})

    def test_main_reads_the_password_from_stdin(self) -> None:
        self.write({})
        with mock.patch.object(sys, "stdin", io.TextIOWrapper(io.BytesIO(b"p\xc3\xa4ss"))):
            swizlogin.main(["configobj", str(self.ini), "misc", "username", "password", "alice", "set"])
        self.assertEqual(self.read()["misc"], {"username": "alice", "password": "p\u00e4ss"})


@unittest.skipIf(importlib.util.find_spec("configobj"), "configobj is installed: the bundled copy would not be used")
class ConfigobjBundledTest(TmpDirTest):
    """Without configobj in the venv, configobj uses the copy Medusa (ext/) or SickGear (lib/) bundle."""

    def test_uses_the_bundled_copy(self) -> None:
        (self.dir / "lib").mkdir()
        (self.dir / "lib" / "configobj.py").write_text(
            "import json\n"
            "from pathlib import Path\n"
            "class ConfigObj(dict):\n"
            "    def __init__(self, path, encoding):\n"
            "        super().__init__(json.loads(Path(path).read_text(encoding=encoding)))\n"
            "        self.path = path\n"
            "    def write(self):\n"
            '        Path(self.path).write_text(json.dumps(self), encoding="utf-8")\n',
            encoding="utf-8",
        )
        ini = self.dir / "config.ini"
        ini.write_text("{}", encoding="utf-8")
        with mock.patch.object(sys, "path", list(sys.path)), mock.patch.dict(sys.modules):
            swizlogin.configobj_login(str(ini), "misc", "username", "password", "alice", "set", "p4ss")
        self.assertEqual(
            json.loads(ini.read_text(encoding="utf-8")), {"misc": {"username": "alice", "password": "p4ss"}}
        )


class MainTest(unittest.TestCase):
    def run_main(self, argv: list[str], stdin: bytes = b"") -> str:
        out = io.StringIO()
        with (
            mock.patch.object(sys, "stdin", io.TextIOWrapper(io.BytesIO(stdin))),
            mock.patch.object(sys, "stdout", out),
        ):
            swizlogin.main(argv)
        return out.getvalue()

    def test_hash_from_stdin(self) -> None:
        self.assertEqual(self.run_main(["deluge-web", "salt"], b"p4ss"), hashlib.sha1(b"saltp4ss").hexdigest() + "\n")

    def test_unknown_command(self) -> None:
        with self.assertRaises(SystemExit) as e:
            self.run_main(["nope"])
        self.assertIn("usage", str(e.exception.code))

    def test_wrong_argument_count(self) -> None:
        with self.assertRaises(SystemExit) as e:
            self.run_main(["deluge-web"])
        self.assertIn("1 arguments expected", str(e.exception.code))


if __name__ == "__main__":
    unittest.main()
