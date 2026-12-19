#!/usr/bin/env python3
"""Compares the versions swizzin pins with the newest upstream releases, and checks that the pinned git tags still
point at their recorded commit. Prints one Markdown line per finding (nothing when all is current), for the weekly
pins-check workflow. Run from the repository root; GITHUB_TOKEN, when set, raises the GitHub API rate limit."""

import json
import os
import re
import subprocess
import sys
import urllib.request
from pathlib import Path

Version = tuple[int, ...]

# Pins held back on purpose, by finding name: what is newer is printed to the job's log, not to the issue, which
# then closes. Each reason says what lifts the hold; issue #422 tracks them
HELD = {
    "Boost": "Boost 1.87 and later removed boost/asio/io_service.hpp, which libtorrent 1.2.20 (RC_1_2, the default "
    "branch) includes: its builds fail until RC_1_2 goes or builds with another Boost",
    "libtorrent-rasterbar": "2.1 links Boost's compiled charconv library, while swizzin uses Boost's headers only: "
    "qBittorrent 5.3.1 and Deluge's binding fail to link against it",
}


def read(path: str) -> str:
    return Path(path).read_text(encoding="utf-8")


def pinned(path: str, name: str) -> str:
    """The value of `name=value` (quotes stripped) in a swizzin file."""
    m = re.search(rf'^\s*{name}="?([^"\s]+)"?', read(path), re.M)
    if not m:
        raise SystemExit(f"{name} not found in {path}")
    return m.group(1)


def table(path: str, name: str) -> dict[str, str]:
    """The ["key"]=value pairs of the `declare -gA name=(...)` table of a swizzin file."""
    m = re.search(rf"declare -gA {name}=\((.*?)\)", read(path), re.S)
    if not m:
        raise SystemExit(f"{name} not found in {path}")
    return dict(re.findall(r'\["([^"]+)"\]=(\S+)', m.group(1)))


def ver(text: str) -> Version:
    return tuple(int(x) for x in re.findall(r"\d+", text))


def http_json(url: str) -> object:
    req = urllib.request.Request(url, headers={"Accept": "application/vnd.github+json", "User-Agent": "pins-check"})
    token = os.environ.get("GITHUB_TOKEN")
    if token and url.startswith("https://api.github.com/"):
        req.add_header("Authorization", f"Bearer {token}")
    with urllib.request.urlopen(req, timeout=60) as resp:
        return json.load(resp)


def latest_release(repo: str) -> str:
    data = http_json(f"https://api.github.com/repos/{repo}/releases/latest")
    assert isinstance(data, dict)
    return str(data["tag_name"])


def release_tags(repo: str) -> list[str]:
    data = http_json(f"https://api.github.com/repos/{repo}/releases?per_page=100")
    assert isinstance(data, list)
    return [str(r["tag_name"]) for r in data if isinstance(r, dict)]


def remote_tags(repo: str) -> dict[str, str]:
    """Tag name to commit, annotated tags dereferenced."""
    out = subprocess.run(
        ["git", "ls-remote", "--tags", f"https://github.com/{repo}.git"],
        check=True,
        capture_output=True,
        text=True,
        timeout=120,
    ).stdout
    tags: dict[str, str] = {}
    for line in out.splitlines():
        sha, ref = line.split("\t")
        name = ref.removeprefix("refs/tags/")
        if name.endswith("^{}"):
            tags[name[:-3]] = sha
        else:
            tags.setdefault(name, sha)
    return tags


def newest(tags: list[str], pattern: str) -> str | None:
    """The tag matching pattern (its first group is the version) with the highest version."""
    found = [(ver(m.group(1)), m.group(1)) for t in tags if (m := re.fullmatch(pattern, t))]
    return max(found)[1] if found else None


def main() -> int:
    findings: list[str] = []

    def add(name: str, line: str) -> None:
        if name in HELD:
            print(f"held: {line.removeprefix('- ')} ({HELD[name]})", file=sys.stderr)
        else:
            findings.append(line)

    def behind(name: str, have: str, latest: str | None, where: str, url: str) -> None:
        # a lookup that finds nothing, or no plain version, fails the job: read as "current", it would close the issue
        if latest is None or not re.fullmatch(r"\d+(\.\d+)+", latest):
            raise SystemExit(f"{name}: no upstream version found ({latest!r}): the check itself needs fixing")
        if ver(latest) > ver(have):
            add(name, f"- **{name}**: {have} pinned, [{latest}]({url}) available (`{where}`)")

    def series(name: str, pins: list[str], tags: list[str], pattern: str, url: str, where: str) -> None:
        """Each pinned series (major.minor) against its newest tag, and a newer series than the newest pinned."""
        groups: dict[Version, str] = {}
        for have in pins:
            key = ver(have)[:2]
            if key not in groups or ver(have) > ver(groups[key]):
                groups[key] = have
        for key, have in sorted(groups.items()):
            prefix = re.escape(".".join(map(str, key)))
            latest = newest(tags, pattern.replace("VERSION", rf"({prefix}\.\d+)"))
            behind(f"{name} {'.'.join(map(str, key))}", have, latest, where, url)
        top = newest(tags, pattern.replace("VERSION", r"(\d+\.\d+\.\d+)"))
        if top and ver(top)[:2] > max(groups):
            add(name, f"- **{name}**: a new series, [{top}]({url}), is not offered (`{where}`)")

    qb = "sources/functions/qbittorrent"
    rt = "sources/functions/rtorrent"
    lt = "sources/functions/libtorrent"
    de = "sources/functions/deluge"

    acme = pinned("sources/functions/letsencrypt", "le_acme_version")
    behind(
        "acme.sh",
        acme,
        latest_release("acmesh-official/acme.sh"),
        "le_acme_version",
        "https://github.com/acmesh-official/acme.sh/releases",
    )

    fpm = http_json("https://rubygems.org/api/v1/versions/fpm/latest.json")
    assert isinstance(fpm, dict)
    behind(
        "fpm",
        pinned("sources/functions/fpm", "fpm_version"),
        str(fpm["version"]),
        "fpm_version",
        "https://rubygems.org/gems/fpm",
    )

    boost = latest_release("boostorg/boost").removeprefix("boost-")
    behind(
        "Boost",
        pinned(lt, "BOOST_VERSION").replace("_", "."),
        boost,
        "BOOST_VERSION",
        "https://github.com/boostorg/boost/releases",
    )

    for name, repo, var in (
        ("qt6-swizzin", "swizzin/qt6_crossbuild", "qt_swizzin_version"),
        ("zlib-ng", "swizzin/zlib-ng-crossbuild", "zlib_ng_version"),
    ):
        behind(name, pinned(qb, var), latest_release(repo), var, f"https://github.com/{repo}/releases")

    behind(
        "ltConfig",
        pinned(de, "ltcver"),
        latest_release("ratanakvlun/deluge-ltconfig").removeprefix("v"),
        "ltcver",
        "https://github.com/ratanakvlun/deluge-ltconfig/releases",
    )

    behind(
        "Listenarr",
        pinned("sources/functions/listenarr", "listenarr_version"),
        newest(release_tags("Listenarrs/Listenarr"), r"v(\d+\.\d+\.\d+)-canary"),
        "listenarr_version",
        "https://github.com/Listenarrs/Listenarr/releases",
    )

    behind(
        "swizdash",
        pinned("sources/functions/swizdash", "swizdash_version"),
        latest_release("3z3qu13l/swizzin-dashboard").removeprefix("v"),
        "swizdash_version, swizdash_sha256",
        "https://github.com/3z3qu13l/swizzin-dashboard/releases",
    )

    behind(
        "fancyindex theme",
        pinned("sources/functions/fancyindex", "fancyindex_version"),
        latest_release("3z3qu13l/nginx-fancyindex-flat-theme"),
        "fancyindex_version",
        "https://github.com/3z3qu13l/nginx-fancyindex-flat-theme/releases",
    )

    series(
        "rTorrent and its libtorrent",
        list(table(rt, "rtorrent_sha256")),
        list(remote_tags("rakshasa/rtorrent")),
        r"vVERSION",
        "https://github.com/rakshasa/rtorrent/releases",
        "rtorrent_sha256, libtorrent_rakshasa_sha256",
    )
    series(
        "qBittorrent",
        list(table(qb, "qbittorrent_sha256")),
        list(remote_tags("qbittorrent/qBittorrent")),
        r"release-VERSION",
        "https://github.com/qbittorrent/qBittorrent/releases",
        'qbittorrent_sha256; a new series: CONTRIBUTING, "Adding a qBittorrent version"',
    )

    lt_tags = remote_tags("arvidn/libtorrent")
    lt_tag = table(lt, "libtorrent_tag")
    lt_commit = table(lt, "libtorrent_commit")
    series(
        "libtorrent-rasterbar",
        [t.removeprefix("v") for t in lt_tag.values()],
        list(lt_tags),
        r"vVERSION",
        "https://github.com/arvidn/libtorrent/releases",
        "libtorrent_tag, libtorrent_commit",
    )
    for branch, tag in lt_tag.items():
        if lt_tags.get(tag) != lt_commit[branch]:
            findings.append(
                f"- **libtorrent-rasterbar {tag}**: the tag now points at {lt_tags.get(tag)}, "
                f"not the pinned {lt_commit[branch]}: builds of {branch} are refused"
            )

    de_tags = remote_tags("deluge-torrent/deluge")
    de_tag = pinned(de, "deluge_tag")
    de_commit = pinned(de, "deluge_commit")
    behind(
        "Deluge",
        de_tag.removeprefix("deluge-"),
        newest(list(de_tags), r"deluge-(\d+\.\d+\.\d+)"),
        "deluge_tag, deluge_commit",
        "https://github.com/deluge-torrent/deluge/releases",
    )
    if de_tags.get(de_tag) != de_commit:
        findings.append(
            f"- **Deluge {de_tag}**: the tag now points at {de_tags.get(de_tag)}, not the pinned {de_commit}: "
            "Deluge builds are refused"
        )

    print("\n".join(findings))
    return 0


if __name__ == "__main__":
    sys.exit(main())
