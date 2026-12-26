# Vendored copies

Local copies of third-party web assets, kept in case their GitHub repository becomes private or is deleted. They are kept byte for byte (see `.gitattributes`).

`club-QuickBox/` is installed by swizzin when GitHub cannot provide the theme (`rutorrent_club_quickbox` in `sources/functions/rutorrent`).

| Folder | Source | Version | License |
|---|---|---|---|
| `club-QuickBox/` | https://github.com/3z3qu13l/club-QuickBox (swizzin's fork of QuickBox/club-QuickBox), branch `main` | commit `63fb70f6bc147014e8cfd991dcab378124dc4985` (2026-12-26), theme 2.7.3 with the fork's fixes | Unlicense |

`club-QuickBox/` holds the runtime files only (the repository's `bin/`, `docs/`, `.github/`, `changelogs/`, README and TRANSLATING are left out).

## Refreshing the copy

```
git clone --depth 1 -b main https://github.com/3z3qu13l/club-QuickBox.git
```

Copy `css images js lang init.js plugin.info plugins.css stable.css style.css LICENSE CHANGELOG.md` into `club-QuickBox/`, then update the table above.

## filemanager-share

The file manager's share plugin (public download links), corrected by swizzin: the upstream release does not work with ruTorrent 5.3. `box rtx` installs this copy (`rutorrent_fm_share_install` in `sources/functions/rutorrent`), and `box update` replaces an installed copy that differs from it.

| Folder | Source | Version | License |
|---|---|---|---|
| `filemanager-share/` | https://github.com/nelu/rutorrent-filemanager-share | tag `v1.5.0`, commit `48f728f62794381b96b56f066223c46db4d2d461` (2025-01-21) | none stated upstream (no LICENSE file) |

Left out: `.dockerignore`, `.github/`, `Dockerfile`, `README.md`, `js/tests.js`, and the 22 files of `lang/` that were the same as `en.js`, which ruTorrent loads for a language that has no file. Tested with ruTorrent 5.3.25 and the file manager at commit `b88cf1faad2a10203ca916cab2004e50beabdbc8`, which swizzin installs since (a server installed earlier keeps the file manager it got then; the plugin needs file manager 1.4 or later, January 2025). An installed `conf.php` stays when `box update` replaces the plugin, and when ruTorrent is removed with its users' settings kept, then installed again.

Changes from upstream, every other file is byte for byte:

- `conf.php`, rewritten. Upstream fills `$conf[...]`, which ruTorrent 5 already holds as a string: getplugins.php and fsh.php stopped with "Cannot access offset of type string on string". The limits are now in `$fmShareLimits` (24 hours at most, as swizzin had), the endpoint is `https://<host>/fancyindex/share.php`, and the encryption key is read from `/install/.rutorrent.share.key`, a random key swizzin writes readable by ruTorrent's PHP account only (upstream reads it from `$_ENV`, empty here, and the plugin then turns itself off).
- `src/FileManagerShare.php`, one line in `__construct`: the share folder was found by asking ruTorrent's cache for the file named `''`, which ruTorrent 5.3 refuses: shares were saved but never listed. It now asks for `_` and drops that name.
- `src/FileManagerShare.php`, `showNotFound()`: parentheses around the file name part. Without them PHP read `'File not found' . is_null($file)` as the condition, and the 404 page was always empty. The name is HTML-escaped: the page is HTML, and a share's file name is chosen by its owner.
- `src/FileManagerShare.php`, `del()`: each entry must be a share file name (32 letters or digits, then `.dat`). Upstream passed the client's value to ruTorrent's cache, which unlinks whatever path it is given.
- `src/FileManagerShare.php`, `downloadShare()`: the download is counted before the file is sent. Upstream wrote the share again afterwards, which brought back a share its owner deleted during the download.
- `src/FileManagerShare.php`, `edit()` and `From()` removed: nothing calls them (the plugin's JavaScript only posts `show`, `add` and `del`, and `share.php` decodes links itself); `edit()` wrote fields the plugin does not keep.
- `src/Crypt.php`, `randomChars()`: tokens come from `random_int` instead of `rand()`. A token opens a share, and `rand()` can be predicted from the tokens a user sees when sharing.
- `src/Crypt.php`, links: sealed with libsodium's `crypto_secretbox` (encrypted and authenticated), a random nonce in front, in URL-safe base64, the key being a BLAKE2b hash of swizzin's key. Upstream used AES-256-CBC with a fixed IV and no MAC: part of a link could be rewritten, and sharing a file always gave the same link. A changed or old-format link is refused like an unknown one. Links made with the upstream format no longer open. Tested by `tests/php/test_share_crypt.php`.
- `views/dialog-view.twig`: the file name and the link are HTML-escaped (`|e`): Twig does not escape on its own here, and a file name in a torrent could run a script in the user's session. The file manager and its media plugin, which swizzin clones, get the same fix from `sources/patches/rutorrent/` (`rutorrent_fm_escape`).
- `src/FileManagerShare.php`, share passwords: kept as a `password_hash()` and checked with `password_verify()`. Upstream encrypted the owner's name with the password as key, quick to guess from the share's `.dat` file. Password-protected shares made before no longer accept their password.
- `share.php`, rewritten. Upstream sets the user named by the link after ruTorrent has loaded, and ruTorrent keeps the anonymous user, profile and settings from its first call: every link answered "not found" (upstream issue #12). The link is now decoded first, with `src/Crypt.php` alone, its user must be a ruTorrent user (`conf/users/<user>`) and its token 32 letters or digits (what the plugin creates: no path), then ruTorrent loads as that user. A link is refused while the key is empty. A refused link answers 404. In swizzin's ruTorrent pool, it then confines the request to that user's files (`swizzin_rutorrent_confine`, `_rutorrent_php_prepend` in `sources/functions/rutorrent`).

## geoip-dbip

swizzin's own ruTorrent plugin, not a copy: a link "IP Geolocation by DB-IP" in the bottom bar while ruTorrent's geoip plugin is installed. DB-IP's free IP to City Lite database, which geoip reads (`scripts/rutorrent-geoip`), is under CC BY 4.0, and DB-IP asks for that link on the pages that show its data. Installed and removed with geoip (`rutorrent_geoip_setup` and `rutorrent_geoip_remove` in `sources/functions/rutorrent`); `box rtx` does not offer to remove it alone.
