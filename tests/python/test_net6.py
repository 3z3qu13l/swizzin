"""The filter of fail2ban's -net6 jails finds the /64 of an address: python3 -m unittest discover -s tests/python"""

import ipaddress
import random
import re
import unittest
from pathlib import Path

HELPER = (Path(__file__).resolve().parents[2] / "sources/functions/fail2ban").read_text(encoding="utf-8")


def patterns() -> list[re.Pattern[str]]:
    """The failregex lines of the filter, as fail2ban reads them for the jail sshd-net6."""
    values = dict(re.findall(r"^(_\w+) = (.+)$", HELPER, re.MULTILINE))
    match = re.search(r"^failregex = (.+(?:\n +\^.+)*)$", HELPER, re.MULTILINE)
    assert match
    found = []
    for line in match[1].split("\n"):
        text = re.sub(r"%\((\w+)\)s", lambda name: values[name[1]], line.strip())
        text = text.replace("<from>", "sshd").replace("<F-ID>", "(?P<fid>").replace("</F-ID>", ")")
        found.append(re.compile(text))
    return found


PATTERNS = patterns()


def network(address: str, jail: str = "sshd") -> str | None:
    """What the action bans for a failure of this address, None when no line of the filter matches."""
    line = f" fail2ban.filter         [123]: INFO    [{jail}] Found {address} - 2026-12-26 10:00:00"
    for pattern in PATTERNS:
        if match := pattern.search(line):
            return f"{match['fid']}:/64"
    return None


class Net6(unittest.TestCase):
    def test_every_form(self) -> None:
        """Each group is 0 or not: every way an address is shortened."""
        rng = random.Random(1)
        self.assertEqual(len(PATTERNS), 4)
        for zeros in range(2**7):
            groups = [0x2001] + [0 if zeros >> bit & 1 else rng.randint(1, 0xFFFF) for bit in range(7)]
            address = str(ipaddress.IPv6Address(":".join(f"{group:x}" for group in groups)))
            with self.subTest(address):
                banned = network(address)
                if banned is None:
                    # its own jail still counts it
                    self.assertTrue(groups[1] == groups[2] == 0 and groups[3])
                else:
                    expected = ipaddress.IPv6Network((address, 64), strict=False)
                    self.assertEqual(ipaddress.IPv6Network(banned), expected)

    def test_not_counted(self) -> None:
        for address in ("203.0.113.5", "fe80::1", "::1"):
            with self.subTest(address):
                self.assertIsNone(network(address))
        self.assertIsNone(network("2001:db8::1", "vsftpd"))


if __name__ == "__main__":
    unittest.main()
