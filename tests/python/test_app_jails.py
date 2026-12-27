"""The fail2ban filters of ZNC, Quassel and Deluge find the address: python3 -m unittest discover -s tests/python"""

import re
import unittest
from pathlib import Path

FUNCTIONS = Path(__file__).resolve().parents[2] / "sources/functions"
VISITOR = "203.0.113.7"


def pattern(app: str) -> re.Pattern[str]:
    """The failregex sources/functions/<app> gives f2b_app_jail_write, <ADDR> as an IPv4 or IPv6 address."""
    text = (FUNCTIONS / app).read_text(encoding="utf-8")
    match = re.search(rf"f2b_app_jail_write {app} .*? '(.+?)' ", text)
    assert match
    return re.compile(match[1].replace("<ADDR>", r"(?P<ip>[0-9a-fA-F.:]*[0-9a-fA-F])"))


class AppJails(unittest.TestCase):
    # as fail2ban gives them to the filter: without the date of a file, with the host and the program of the journal
    def found(self, app: str, line: str) -> str | None:
        match = pattern(app).search(line)
        return match["ip"] if match else None

    def test_znc(self) -> None:
        self.assertEqual(self.found("znc", f"[] [bob] failed to login from {VISITOR}"), VISITOR)
        self.assertEqual(self.found("znc", "[] [bob] failed to login from 2001:db8::7"), "2001:db8::7")
        forged = f"[] [x] failed to login from 192.0.2.1] failed to login from {VISITOR}"
        self.assertEqual(self.found("znc", forged), VISITOR)
        self.assertIsNone(self.found("znc", f"[] [bob] connected to ZNC from {VISITOR}"))

    def test_quassel(self) -> None:
        self.assertEqual(self.found("quassel", f' [Info ] Invalid login attempt from {VISITOR} as "bob"'), VISITOR)
        self.assertEqual(self.found("quassel", ' [Info ] Invalid login attempt from 2001:db8::7 as "b"'), "2001:db8::7")
        # the second line of a name that holds a line break
        self.assertIsNone(self.found("quassel", 'Invalid login attempt from 192.0.2.1 as "y"'))
        self.assertIsNone(self.found("quassel", f" [Info ] Non-authed client disconnected: {VISITOR}"))

    def test_deluge(self) -> None:
        source = "00:29:07 [ERROR   ][deluge.ui.web.auth         :1653]"
        web = f"host deluge-web[12]: {source} Login failed (ClientIP {VISITOR})"
        self.assertEqual(self.found("deluge", web), VISITOR)
        daemon = (
            "host deluged[12]: 00:29:07 [ERROR   ][deluge.core.rpcserver         :287 ] "
            f"Deluge client authentication error made from: {VISITOR}:51234 (Password does not match)"
        )
        self.assertEqual(self.found("deluge", daemon), VISITOR)
        self.assertIsNone(self.found("deluge", web.replace("ERROR   ", "INFO    ").replace("failed", "success")))


if __name__ == "__main__":
    unittest.main()
