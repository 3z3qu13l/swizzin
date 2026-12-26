"""Tests of sources/python/swizconf.py: python3 -m unittest discover -s tests/python"""

import importlib.util
import unittest
from pathlib import Path

SOURCE = Path(__file__).resolve().parents[2] / "sources" / "python" / "swizconf.py"
spec = importlib.util.spec_from_file_location("swizconf", SOURCE)
assert spec and spec.loader
swizconf = importlib.util.module_from_spec(spec)
spec.loader.exec_module(swizconf)

INI_KEPT = """__version__ = 19
[misc]
host = 127.0.0.1
port = 1234
complete_dir = /data/done
[servers]
[[news.example]]
host = news.example
port = 563
"""
INI_NEW = "[misc]\nhost = 0.0.0.0\nport = 65080\ncomplete_dir = ~/Downloads\nurl_base = sabnzbd"

XML_KEPT = """<?xml version="1.0"?>
<NetworkConfiguration>
  <BaseUrl>/jellyfin</BaseUrl>
  <LocalNetworkAddresses>
    <string>127.0.0.1</string>
  </LocalNetworkAddresses>
  <KnownProxies>
    <string>10.0.0.1</string>
  </KnownProxies>
</NetworkConfiguration>
"""
XML_NEW = """<NetworkConfiguration>
  <BaseUrl />
  <EnableHttps>true</EnableHttps>
  <LocalNetworkAddresses />
</NetworkConfiguration>"""


class MergeTest(unittest.TestCase):
    def test_ini_stays_in_its_section(self) -> None:
        out = swizconf.merge(INI_KEPT, INI_NEW, ["host", "port", "url_base"])
        self.assertIn("[misc]\nurl_base = sabnzbd\nhost = 0.0.0.0\nport = 65080\ncomplete_dir = /data/done\n", out)
        self.assertIn("host = news.example\nport = 563", out)

    def test_missing_section_is_added(self) -> None:
        self.assertEqual(swizconf.merge("a = 1", "[misc]\nport = 2", ["port"]), "a = 1\n[misc]\nport = 2")

    def test_flat_keys(self) -> None:
        kept = 'MusicFolder = "/data/music"\nPort = "1"\n[Scanner]\nPort = "9"'
        new = 'MusicFolder = "/home/u/music"\nPort = "2"\nBaseUrl = ""'
        self.assertEqual(
            swizconf.merge(kept, new, ["Port", "BaseUrl"]),
            'BaseUrl = ""\nMusicFolder = "/data/music"\nPort = "2"\n[Scanner]\nPort = "9"',
        )

    def test_key_the_template_lacks_goes(self) -> None:
        self.assertEqual(
            swizconf.merge("A_LISTEN=127.0.0.1\nA_PORT=1\nB=2", "A_PORT=5", ["A_PORT", "A_LISTEN"]), "A_PORT=5\nB=2"
        )

    def test_nested_key(self) -> None:
        new = "server:\n  port: 5\n  address: 127.0.0.1"
        self.assertEqual(
            swizconf.merge("server:\n  port: 1\n  address: 0.0.0.0\nkomga:\n  x: 1", new, ["port", "address"]),
            "server:\n  port: 5\n  address: 127.0.0.1\nkomga:\n  x: 1",
        )
        with self.assertRaises(ValueError):
            swizconf.merge("komga:\n  x: 1", new, ["port"])

    def test_optional_key(self) -> None:
        self.assertEqual(swizconf.merge("A = 1", "A = 2\nB = 3", ["+A", "+B"]), "B = 3\nA = 1")
        out = swizconf.merge(XML_KEPT, XML_NEW, ["+BaseUrl", "+EnableHttps"])
        self.assertIn("<BaseUrl>/jellyfin</BaseUrl>", out)
        self.assertIn("<EnableHttps>true</EnableHttps>", out)

    def test_ambiguous_keys(self) -> None:
        yaml = "server:\n  port: 5"
        for kept, new, key in (
            ("A=1\nA=2", "A=3", "A"),
            ('address = "0.0.0.0"', 'Address = "127.0.0.1"', "Address"),
            ("management:\n  server:\n    port: 1\nserver:\n  port: 2", yaml, "port"),
            ("server:\n    port: 1", yaml, "port"),
        ):
            with self.subTest(kept=kept), self.assertRaises(ValueError):
                swizconf.merge(kept, new, [key])

    def test_xml(self) -> None:
        out = swizconf.merge(XML_KEPT, XML_NEW, ["BaseUrl", "EnableHttps", "LocalNetworkAddresses"])
        self.assertIn("<BaseUrl />", out)
        self.assertIn("<EnableHttps>true</EnableHttps>", out)
        self.assertNotIn("127.0.0.1", out)
        self.assertIn("<string>10.0.0.1</string>", out)
        self.assertTrue(out.startswith("<?xml") and out.endswith("</NetworkConfiguration>"))

    def test_xml_cut_short(self) -> None:
        with self.assertRaises(ValueError):
            swizconf.merge("<Config>\n  <Port>1</Port>", "<Config>\n  <Port>2</Port>\n</Config>", ["Port"])


if __name__ == "__main__":
    unittest.main()
