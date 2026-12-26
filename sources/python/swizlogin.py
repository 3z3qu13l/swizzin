#!/usr/bin/env python3
"""Password hashes and logins of the apps swizzin installs, each written the way the app itself does.

Run as root with swizpy, or as an app's account with python3 -I -c "$code", $code from swizpy_code
(sources/functions/swizpy).
Usage: swizlogin.py <command> [args], the password (or hash) on stdin, out of the process list. Prints the hash for the
hash commands; the login commands exit 1 with a message on stderr when they leave the login as it is.
Standard library only, Python 3.11 or newer: calibreweb and configobj run with the app's own venv.
"""

import base64
import datetime
import hashlib
import json
import os
import sqlite3
import sys
import tempfile
import time
import uuid
from collections.abc import Callable


def _b64(data: bytes) -> str:
    return base64.b64encode(data).decode()


def deluge_web_hash(password: bytes, salt: str) -> str:
    """The pwd_sha1 of Deluge's web.conf: SHA-1 of the salt then the password."""
    return hashlib.sha1(salt.encode("utf-8") + password).hexdigest()


def deluge_host_id(now: float | None = None) -> str:
    """A host id for Deluge's hostlist.conf, made as Deluge does."""
    return hashlib.sha1(str(time.time() if now is None else now).encode("utf-8")).hexdigest()


def qbittorrent_hash(password: bytes, salt: bytes | None = None) -> str:
    """WebUI\\Password_PBKDF2 of qBittorrent.conf: PBKDF2-HMAC-SHA512, 100000 rounds, 16 byte salt, 64 byte key."""
    salt = uuid.uuid4().bytes if salt is None else salt
    return _b64(salt) + ":" + _b64(hashlib.pbkdf2_hmac("sha512", password, salt, 100000, 64))


def sportarr_hash(password: bytes, salt: bytes | None = None) -> str:
    """Sportarr's SimpleAuthService: PBKDF2-HMAC-SHA512, 210000 rounds, 16 byte salt, 32 byte key. "<key> <salt>"."""
    salt = os.urandom(16) if salt is None else salt
    return _b64(hashlib.pbkdf2_hmac("sha512", password, salt, 210000, 32)) + " " + _b64(salt)


def tautulli_hash(password: bytes, salt: bytes | None = None) -> str:
    """Tautulli's make_hash: PBKDF2-HMAC-SHA256, 600000 rounds, its base64 salt as the salt, 24 byte key."""
    b64salt = base64.b64encode(os.urandom(16) if salt is None else salt)
    key = hashlib.pbkdf2_hmac("sha256", password, b64salt, 600000, 24)
    return f"PBKDF2$sha256$600000${b64salt.decode()}${_b64(key)}"


def servarr_login(db: str, user: str, rounds: int, mode: str, password: bytes, salt: bytes | None = None) -> None:
    """The login of an *arr app in its database (Users table, of which the app reads exactly one row). mode: "set"
    (makes the user the only login) or "own" (changes the user's password, or adds the user to an empty table, and
    fails when the login is someone else's). Hashed as the app does: PBKDF2-HMAC-SHA512, 16 byte salt, 32 byte key."""
    user = user.lower()
    if not os.path.isfile(db):
        sys.exit(db + " does not exist yet")
    con = sqlite3.connect(db)
    try:
        if "Salt" not in [c[1] for c in con.execute("PRAGMA table_info(Users)")]:
            sys.exit(db + " has no Users table with a Salt column")
        names: list[str] = [r[0] for r in con.execute("SELECT Username FROM Users")]
        if mode == "own" and names and names != [user]:
            sys.exit(db + ": its login is " + ", ".join(names) + ", not " + user + ", left as it is")
        salt = os.urandom(16) if salt is None else salt
        row = (_b64(hashlib.pbkdf2_hmac("sha512", password, salt, rounds, 32)), _b64(salt), rounds)
        with con:
            if mode == "own" and names:
                con.execute("UPDATE Users SET Password = ?, Salt = ?, Iterations = ? WHERE Username = ?", row + (user,))
            else:
                con.execute("DELETE FROM Users")
                con.execute(
                    "INSERT INTO Users (Password, Salt, Iterations, Identifier, Username) VALUES (?, ?, ?, ?, ?)",
                    row + (str(uuid.uuid4()), user),
                )
    finally:
        con.close()


def listenarr_login(db: str, user: str, password: bytes, salt: bytes | None = None) -> None:
    """Creates the user's Listenarr admin account, or changes its password, and ends its sessions. Hashed as
    Listenarr's UserService does: PBKDF2-HMAC-SHA256, 100000 rounds, "<base64 salt>:<base64 key>"."""
    salt = os.urandom(16) if salt is None else salt
    pwhash = _b64(salt) + ":" + _b64(hashlib.pbkdf2_hmac("sha256", password, salt, 100000, 32))
    con = sqlite3.connect(db, timeout=30)
    try:
        with con:
            updated = con.execute("UPDATE Users SET PasswordHash = ?, IsAdmin = 1 WHERE Username = ?", (pwhash, user))
            if updated.rowcount == 0:
                now = datetime.datetime.now(datetime.UTC).strftime("%Y-%m-%d %H:%M:%S")
                con.execute(
                    "INSERT INTO Users (Username, PasswordHash, IsAdmin, CreatedAt) VALUES (?, ?, 1, ?)",
                    (user, pwhash, now),
                )
            con.execute("DELETE FROM UserSessions WHERE Username = ?", (user,))
    finally:
        con.close()


def requestrr_login(conf: str, template: str, user: str, password: bytes, key: str | None = None) -> None:
    """Writes the login into Requestrr's settings.json, made from <template> when missing. A new private key salts the
    hash (PBKDF2-HMAC-SHA1, 10000 rounds, 32 bytes) and signs the logins. The file is replaced in one rename."""
    try:
        with open(conf, encoding="utf-8-sig") as f:
            settings = json.load(f)
    except FileNotFoundError:
        with open(template, encoding="utf-8-sig") as f:
            settings = json.load(f)
    key = str(uuid.uuid4()) if key is None else key
    settings["Authentication"].update(
        Username=user,
        PrivateKey=key,
        Password=_b64(hashlib.pbkdf2_hmac("sha1", password, key.encode(), 10000, 32)),
    )
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(conf))
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        json.dump(settings, f, ensure_ascii=False, indent=2)
    os.replace(tmp, conf)


def shinkro_login(db: str, user: str, pwhash: str) -> None:
    """Puts an argon2id hash as the password of the user's shinkro login. Fails when the user has none."""
    con = sqlite3.connect("file:" + db + "?mode=rw", uri=True, timeout=30)
    try:
        with con:
            n = con.execute(
                "UPDATE users SET password = ?, updated_at = CURRENT_TIMESTAMP WHERE username = ?", (pwhash, user)
            ).rowcount
    finally:
        con.close()
    if n != 1:
        sys.exit(db + ": no shinkro login " + user)


def calibreweb_set_admin(db: str, library: str, password: str) -> None:
    """Sets the password of calibre-web's admin, hashed with calibre-web's werkzeug, and its library folder when
    <library> is not empty. With calibre-web's venv python."""
    from werkzeug.security import generate_password_hash

    con = sqlite3.connect(db, timeout=30)
    try:
        with con:
            if (
                con.execute(
                    "UPDATE user SET password = ? WHERE name = ?", (generate_password_hash(password), "admin")
                ).rowcount
                != 1
            ):
                sys.exit("no admin user in " + db)
            if library:
                con.execute("UPDATE settings SET config_calibre_dir = ?", (library,))
    finally:
        con.close()


def calibreweb_change_admin(db: str, old: str, new: str) -> None:
    """Changes the password of calibre-web's admin from <old> to <new>, hashed with calibre-web's werkzeug. Exits 1,
    nothing changed, when its password is not <old>: one set by hand, or another user's. With its venv python."""
    from werkzeug.security import check_password_hash, generate_password_hash

    con = sqlite3.connect("file:" + db + "?mode=rw", uri=True, timeout=30)
    try:
        with con:
            row = con.execute("SELECT password FROM user WHERE name = ?", ("admin",)).fetchone()
            if not row:
                sys.exit("no admin user in " + db)
            if not check_password_hash(row[0] or "", old):
                sys.exit(db + ": the admin's password is not the old one, left as it is")
            con.execute("UPDATE user SET password = ? WHERE name = ?", (generate_password_hash(new), "admin"))
    finally:
        con.close()


def calibreweb_admin_state(db: str) -> str:
    """The state of calibre-web's admin: "default" while it still has its default password, admin123, "changed" once
    it has another. With no account named admin: "renamed", or "default" when one of its administrators has that
    password. Read only, with its venv python."""
    from werkzeug.security import check_password_hash

    con = sqlite3.connect("file:" + db + "?mode=ro", uri=True, timeout=30)
    try:
        rows = con.execute("SELECT password FROM user WHERE name = ?", ("admin",)).fetchall()
        state = "changed" if rows else "renamed"
        # the first bit of the role is the administrator's
        rows = rows or con.execute("SELECT password FROM user WHERE role & 1").fetchall()
    finally:
        con.close()
    return "default" if any(check_password_hash(row[0] or "", "admin123") for row in rows) else state


def configobj_login(path: str, section: str, ukey: str, pkey: str, user: str, mode: str, password: str) -> None:
    """The login of a ConfigObj ini (SABnzbd, Medusa, SickChill, SickGear), written with the configobj the app reads,
    which quotes any password right. mode "set", or "own" (fails when the login is someone else's). Without configobj
    in the venv, the one Medusa (ext/) or SickGear (lib/) bundle next to their config. Refuses an encryption_version
    other than 0 in [General]: the app would take the password for an encrypted one."""
    try:
        from configobj import ConfigObj
    except ImportError:
        sys.path[:0] = [os.path.join(os.path.dirname(path), d) for d in ("ext", "lib")]
        from configobj import ConfigObj
    if not os.path.isfile(path):
        sys.exit(path + " does not exist yet")
    c = ConfigObj(path, encoding="utf-8")
    if str(c.get("General", {}).get("encryption_version", "0")) != "0":
        sys.exit(path + ": its passwords are encrypted (encryption_version), login left as it is")
    if section not in c:
        c[section] = {}
    if mode == "own" and c[section].get(ukey, "") != user:
        sys.exit(path + ": its login is not " + user + ", left as it is")
    c[section][ukey] = user
    c[section][pkey] = password
    c.write()


def _stdin() -> bytes:
    return sys.stdin.buffer.read()


# command: (number of arguments, runner)
COMMANDS: dict[str, tuple[int, Callable[[list[str]], None]]] = {
    "deluge-web": (1, lambda a: print(deluge_web_hash(_stdin(), a[0]))),
    "deluge-host-id": (0, lambda a: print(deluge_host_id())),
    "qbittorrent": (0, lambda a: print(qbittorrent_hash(_stdin()))),
    "sportarr": (0, lambda a: print(sportarr_hash(_stdin()))),
    "tautulli": (0, lambda a: print(tautulli_hash(_stdin()))),
    "servarr": (4, lambda a: servarr_login(a[0], a[1], int(a[2]), a[3], _stdin())),
    "listenarr": (2, lambda a: listenarr_login(a[0], a[1], _stdin())),
    "requestrr": (3, lambda a: requestrr_login(a[0], a[1], a[2], _stdin())),
    "shinkro": (2, lambda a: shinkro_login(a[0], a[1], _stdin().decode("utf-8"))),
    "calibreweb-set-admin": (2, lambda a: calibreweb_set_admin(a[0], a[1], _stdin().decode("utf-8"))),
    "calibreweb-change-admin": (1, lambda a: calibreweb_change_admin(a[0], *_stdin().decode("utf-8").split("\0", 1))),
    "calibreweb-admin-state": (1, lambda a: print(calibreweb_admin_state(a[0]))),
    "configobj": (6, lambda a: configobj_login(a[0], a[1], a[2], a[3], a[4], a[5], _stdin().decode("utf-8"))),
}


def main(argv: list[str]) -> None:
    if not argv or argv[0] not in COMMANDS:
        sys.exit("usage: swizlogin.py <" + "|".join(COMMANDS) + "> [args]")
    nargs, run = COMMANDS[argv[0]]
    if len(argv) - 1 != nargs:
        sys.exit("swizlogin.py " + argv[0] + ": " + str(nargs) + " arguments expected")
    run(argv[1:])


if __name__ == "__main__":
    main(sys.argv[1:])
