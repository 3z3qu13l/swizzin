"""Tests of .github/scripts/check_apps.py and check_copies.py: python3 -m unittest discover -s tests/python"""

import importlib.util
import tempfile
import unittest
from pathlib import Path
from types import ModuleType

SCRIPTS = Path(__file__).resolve().parents[2] / ".github" / "scripts"


def load(name: str) -> ModuleType:
    spec = importlib.util.spec_from_file_location(name, SCRIPTS / f"{name}.py")
    assert spec and spec.loader
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


check_apps = load("check_apps")
check_copies = load("check_copies")

HELPERS = """function app_swap() {
    release_swap app
}
release_swap() {
    :
}
nginx_login_limit() {
    :
}
_keep_user_conf() {
    :
}
"""
SETTINGS = "_as_user me tee /home/me/.config/app/config.yaml > /dev/null << EOF\n"


class Apps(unittest.TestCase):
    def found(self, **scripts: str) -> list[str]:
        """What the checks say of a checkout with these scripts, named <folder>_<app>."""
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            for name, text in {"functions_helpers": HELPERS, **scripts}.items():
                kind, app = name.split("_", 1)
                path = root / ("sources/functions" if kind == "functions" else f"scripts/{kind}")
                path.mkdir(parents=True, exist_ok=True)
                (path / (app if kind == "functions" else f"{app}.sh")).write_text(text, encoding="utf-8")
            return [line.split(":")[0] for line in check_apps.problems(root)]

    def test_rollback(self) -> None:
        self.assertEqual(self.found(upgrade_app="unzip app.zip\n"), ["scripts/upgrade/app.sh"])
        self.assertEqual(self.found(upgrade_app="# app_swap\nunzip app.zip\n"), ["scripts/upgrade/app.sh"])
        self.assertEqual(self.found(upgrade_app="# no-rollback: apt\n"), ["scripts/upgrade/app.sh"])
        self.assertEqual(self.found(upgrade_app="app_swap || exit 1\n"), [])
        self.assertEqual(self.found(upgrade_app="# no-rollback: apt keeps no older package\n"), [])
        by_name = "upgrade_release app App me/app /opt/app\n"
        self.assertEqual(self.found(upgrade_app=by_name), ["scripts/upgrade/app.sh"])
        helper = "function app_download_latest() {\n    app_swap\n}\n"
        self.assertEqual(self.found(upgrade_app=by_name, functions_app=helper), [])

    def test_login_limit(self) -> None:
        site = 'auth_basic "What\'s the password?";\n'
        self.assertEqual(self.found(nginx_app=site), [])
        for text in ("location /app {}\n", site + "auth_basic off;\n"):
            self.assertEqual(self.found(nginx_app=text), ["scripts/nginx/app.sh"])
            self.assertEqual(self.found(nginx_app=text + "$(nginx_login_limit post)\n"), [])
            self.assertEqual(self.found(nginx_app=text, tests_app="check_refused_banned App app\n"), [])

    def test_kept_settings(self) -> None:
        remove = 'if ask_purge app "Delete?"; then\n'
        self.assertEqual(self.found(install_app=SETTINGS), [])
        self.assertEqual(self.found(install_app=SETTINGS, remove_app=remove), ["scripts/install/app.sh"])
        self.assertEqual(self.found(install_app="_keep_user_conf me x port\n" + SETTINGS, remove_app=remove), [])

        shared = 'remove_app() {\n    cat << EOF\n}\nEOF\n    ask_purge "$1" "Delete?"\n}\nask_purge() {\n    :\n}\n'
        found = self.found(install_app=SETTINGS, remove_app="remove_app app App\n", functions_app=shared)
        self.assertEqual(found, ["scripts/install/app.sh"])

    def test_repository(self) -> None:
        add = "add-apt-repository ppa:app/ppa -y\n"
        self.assertEqual(self.found(functions_app=add), ["sources/functions/app"])
        self.assertEqual(self.found(functions_apt=add), [])
        self.assertEqual(self.found(remove_app="add-apt-repository --remove ppa:app/ppa -y\n"), [])

    def test_owners(self) -> None:
        self.assertEqual(self.found(install_app='find "$d" -exec chown -h me {} +\n'), ["scripts/install/app.sh"])
        self.assertEqual(self.found(install_app='find "$d" -execdir chown -h me {} +\n'), [])


class Copies(unittest.TestCase):
    block = "\n".join(f"command {number}" for number in range(8))

    def test_copies(self) -> None:
        count, blocks = check_copies.copies({"a": f"one\n{self.block}\ntwo", "b": f"# why\n\t{self.block}"})
        self.assertEqual(count, 16)
        self.assertEqual(blocks, ["b:2-9: 8 lines also in a", "a:2-9: 8 lines also in b"])

    def test_different(self) -> None:
        short = self.block.rsplit("\n", 1)[0]
        self.assertEqual(check_copies.copies({"a": self.block, "b": short}), (0, []))


if __name__ == "__main__":
    unittest.main()
