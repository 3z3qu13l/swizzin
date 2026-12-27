"""Tests of sources/python/swizxml.py: python3 -m unittest discover -s tests/python"""

import importlib.util
import io
import sys
import unittest
from pathlib import Path
from unittest import mock

SOURCE = Path(__file__).resolve().parents[2] / "sources" / "python" / "swizxml.py"
spec = importlib.util.spec_from_file_location("swizxml", SOURCE)
assert spec and spec.loader
swizxml = importlib.util.module_from_spec(spec)
spec.loader.exec_module(swizxml)

SERVARR = """<Config>
  <BindAddress>*</BindAddress>
  <Port>8989</Port>
  <UrlBase>/sonarr</UrlBase>
  <ApiKey>0123456789abcdef0123456789abcdef</ApiKey>
  <AuthenticationMethod>Forms</AuthenticationMethod>
  <Branch></Branch>
</Config>
"""


class XmlValueTest(unittest.TestCase):
    def test_elements(self) -> None:
        self.assertEqual(swizxml.xml_value(SERVARR, "Port"), "8989")
        self.assertEqual(swizxml.xml_value(SERVARR, "UrlBase"), "/sonarr")
        self.assertEqual(swizxml.xml_value(SERVARR, "Branch"), "")
        self.assertIsNone(swizxml.xml_value(SERVARR, "SslPort"))

    def test_nested_and_root(self) -> None:
        answer = (
            '<?xml version="1.0" encoding="UTF-8"?><user id="1"><authentication-token>t0k</authentication-token></user>'
        )
        self.assertEqual(swizxml.xml_value(answer, "authentication-token"), "t0k")
        self.assertEqual(swizxml.xml_value("<BaseUrl>/jf</BaseUrl>", "BaseUrl"), "/jf")

    def test_root_attribute_with_entities(self) -> None:
        prefs = (
            '<?xml version="1.0" encoding="utf-8"?>\n<Preferences MachineIdentifier="abc" PlexOnlineToken="a&amp;b"/>'
        )
        self.assertEqual(swizxml.xml_value(prefs, "@PlexOnlineToken"), "a&b")
        self.assertIsNone(swizxml.xml_value(prefs, "@Missing"))

    def test_a_tag_in_a_comment_is_not_read(self) -> None:
        self.assertEqual(swizxml.xml_value("<Config><!-- <Port>1</Port> --><Port>2</Port></Config>", "Port"), "2")

    def test_not_xml(self) -> None:
        self.assertIsNone(swizxml.xml_value("<Config><Port>1</Port>", "Port"))
        self.assertIsNone(swizxml.xml_value("", "Port"))


class MainTest(unittest.TestCase):
    def run_main(self, argv: list[str], stdin: str) -> str:
        out = io.StringIO()
        with mock.patch.object(sys, "stdin", io.StringIO(stdin)), mock.patch.object(sys, "stdout", out):
            swizxml.main(argv)
        return out.getvalue()

    def test_prints_the_value(self) -> None:
        self.assertEqual(self.run_main(["ApiKey"], SERVARR), "0123456789abcdef0123456789abcdef\n")

    def test_several_values(self) -> None:
        self.assertEqual(self.run_main(["Port", "SslPort", "UrlBase"], SERVARR), "8989\n\n/sonarr\n")
        # one line each, whatever the value
        self.assertEqual(self.run_main(["A", "B"], "<X><A>1\n2</A><B>3</B></X>"), "1 2\n3\n")

    def test_fails_when_none_is_there(self) -> None:
        with self.assertRaises(SystemExit) as e:
            self.run_main(["SslPort", "Missing"], SERVARR)
        self.assertEqual(e.exception.code, 1)

    def test_fails_when_missing(self) -> None:
        with self.assertRaises(SystemExit) as e:
            self.run_main(["SslPort"], SERVARR)
        self.assertEqual(e.exception.code, 1)

    def test_usage(self) -> None:
        for argv in ([], ["@"], ["a", ""]):
            with self.assertRaises(SystemExit) as e:
                self.run_main(argv, SERVARR)
            self.assertIn("usage", str(e.exception.code))


if __name__ == "__main__":
    unittest.main()
