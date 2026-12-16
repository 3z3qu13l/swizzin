# Test matrix

What to test for each application, and what "it works" means for each `box` command. Use it before a release, after a change to a shared script (`scripts/box`, `sources/functions/*`), or to check a new server.

The matrix lists what the scripts provide. A `—` cell is not a test to skip: the command does not exist for that application. Check that it says so cleanly (for example `box upgrade bazarr` answers "Upgrade script for bazarr does not exist").

## Where to test

Never on a production server. Use a test VM with a snapshot, so you can go back to a clean state.

| Target | When |
|---|---|
| Debian 13 (trixie), amd64 | Every row, first |
| Ubuntu 26.04 (resolute), amd64 | Every row before a release; also for anything touching `sudo`, `test` or permissions (Rust rewrites of coreutils and sudo) |
| Debian 12 (bookworm), Ubuntu 24.04 (noble) | Install and test of the apps a change touches: older git, PHP and Qt |
| arm64 | Install and test of apps with a downloaded binary (Arch column) |

Run the server with **two users**: the master and a second one added with `box adduser`. Many bugs only show for the user who is not the master.

## What "it works" means

### `box install <app>`

- [ ] The command ends with SUCCESS and `echo $?` prints `0`.
- [ ] `/install/.<app>.lock` exists.
- [ ] The service is active: `systemctl status <service>` (the unit name is in the matrix notes when it differs from the app).
- [ ] The web page opens (Web column) and asks for a login. The master's name and password work.
- [ ] The app's main feature works once (add a torrent, scan a library, search an indexer…).
- [ ] No password shows in `/root/logs/swizzin.log` or in `ps aux` while it runs.
- [ ] Medusa, SickChill, SickGear, NZBHydra, Sonarr, Radarr, Lidarr, Prowlarr, calibre-web, Jellyfin, Emby (unit `emby-server`), Shell In A Box and Webmin: another machine cannot reach the app's port (nor, for Jellyfin, Emby and calibre-web, its nginx page) while the install runs, and `journalctl -b | grep -i 'BPF/cgroup firewalling'` is empty; once it ends, `/etc/systemd/system/<unit>.service.d/swizzin-firststart.conf` is gone and the app answers again. Stopped with Ctrl+C after the app has started, the install stops the unit, warns, and leaves the drop-in; `box install <app>` again deletes it.
- [ ] Without nginx installed: the app is on its own port, or the install refuses with a clear message ("needs nginx" in the notes).
- [ ] Unattended: the questions can be answered by the environment variables in the Env column (see `unattended.example.env`).

### `box upgrade <app>`

- [ ] Ends with SUCCESS, `echo $?` prints `0`, the version shown in the app is the new one.
- [ ] Settings, users and data are still there.
- [ ] Running it a second time changes nothing and shows no error.
- [ ] If the download fails (cut the network), the old version stays in place and still works.
- [ ] `box upgrade --all` upgrades every installed app except deluge, nginx, qbittorrent, rtorrent and syncthing, which it names as skipped.

### `box remove <app>`

- [ ] Ends with SUCCESS, `echo $?` prints `0`.
- [ ] Nothing is left: the lock in `/install`, the systemd unit, `/opt/<app>`, the config folder (unless the app's notes say `box remove` asks and the answer was no), `/etc/nginx/apps/<app>.conf`, the apt source in `/etc/apt/sources.list.d/`.
- [ ] `nginx -t` passes and the other apps still open.
- [ ] `apt autoremove` did not take a library another app uses.
- [ ] `box install <app>` again works.

### `box test <app>`

- [ ] With the app running: passes, `echo $?` prints `0`.
- [ ] With the app stopped (`systemctl stop <service>`): fails, `echo $?` prints `1`. A test that passes with the app down checks nothing.
- [ ] Behind the site password, the test also checks that a request without a login gets nginx's 401 (apps with a login of their own, which nginx lets everyone reach, are not checked). Copy the app's conf first (`cp /etc/nginx/apps/<app>.conf /root/<app>.conf.bak`; for Resilio Sync, Listenarr and swizdash, their file in `/etc/nginx/sites-enabled/`), delete its `auth_basic` lines, `systemctl reload nginx`: `box test <app>` fails. Then `mv /root/<app>.conf.bak /etc/nginx/apps/<app>.conf` and `systemctl reload nginx` (many nginx scripts only write their file when it is missing: running one again restores nothing).
- [ ] Transmission, qBittorrent, Deluge (`box test deluge` and `box test delugeweb`), Flood, autobrr and qui, with two users: the test logs each user in to their own instance (deluged: no login check), checks that a request without a login is refused (Transmission and Flood: 401; qBittorrent, autobrr and qui: 403; deluge-web: "Not authenticated"), and checks that the instance's own accounts are this user's only (Transmission's `rpc-username`, qBittorrent's `WebUI\Username`, deluged's `auth` file with the user and `localclient`, Flood's `users.db`, autobrr's and qui's database; deluge-web has a password only). No test sends another user's password. Run `box test qbittorrent` six times in a row: every run passes. Add a second account to one instance (for deluged: a line `other:pass:10` in `~/.config/deluge/auth`, then `systemctl restart deluged@<user>`): its test fails and names that account. Take it out again. Likewise, `WebUI\LocalHostAuth=false` in one user's `qBittorrent.conf` (qBittorrent stopped while you edit it, then started): `box test qbittorrent` fails, saying it answered 200 without a login. Put it back.
- [ ] Gotify, Kavita, Komga, Navidrome, FileBrowser Quantum and transfer.sh: the test checks that the app answers on its own port, also without nginx.
- [ ] "gen." in the matrix: no dedicated test, `box test` runs the generic one (service named like the app, port read from its nginx conf, page through nginx). On the Ubuntu 26.04 test VM it passed for calibreweb, netdata, ombi, sabnzbd, tautulli and webmin; letsencrypt fails it.

### `box chpasswd <user>`

Change the password of the master, then of the second user.

- [ ] The new password works on the site password (nginx) and on each app marked in the chpasswd column. For an app whose Notes say "chpasswd only warns", `box chpasswd <master>` prints "Change the <App> password in <App>'s settings too" instead.
- [ ] The old password no longer works.
- [ ] A password with a space, `'`, `"`, `\`, an accent, or starting with `-` works too.

### `box adduser <user>` and `box deluser <user>`

For the apps marked in the Users column, each user gets their own instance.

- [ ] After `adduser`: the new user's instance runs (`systemctl status <app>@<user>`) and opens with the new user's login.
- [ ] The other users' instances were not restarted.
- [ ] When the new user's setup fails (for example `~/.config` is a link to a folder the user cannot write): `adduser` warns "<App> was not set up for <user> and is not started", and `systemctl is-enabled <app>@<user>` says `disabled` (Transmission: the user's `settings.json` is not replaced by defaults).
- [ ] After `deluser`: the instance, its config and its nginx conf are gone, and the other users still work.
- [ ] `box deluser <user> </dev/null` refuses with nothing deleted; `DELUSER_CONFIRM=<other> box deluser <user>` refuses; `DELUSER_CONFIRM=<user> box deluser <user>` deletes. `box deluser <master>` refuses, also after `box chpasswd <master>`.

### `box remove nginx`

- [ ] Each "own port" app opens on `http://<server>:<port>/` (the port is in the warning) and asks for its login.
- [ ] Each "removed" app is gone: no lock in `/install`, `box install nginx` does not bring it back, `box install <app>` does.
- [ ] Each "unreachable" app gets its warning.
- [ ] Each "snakeoil" app still starts and serves TLS (vsftpd: `openssl s_client -starttls ftp -connect 127.0.0.1:21`).
- [ ] No other package goes: `ssl-cert` and what depends on it (cups, PostgreSQL, vsftpd) stay, and PHP stays with a warning when another package needs it or Nextcloud is installed (`dpkg -l | grep ^ii` before and after).
- [ ] `box install nginx` puts every "own port" app back behind the site.
- [ ] The apps with their own HTTPS port (Web "port") come back on the same port as before `box remove nginx`.

## Matrix

Legend: ☐ to test, — not provided, gen. generic test.

- **Web**: `/<app>/` is a page under the main site, behind nginx. "port" is its own HTTPS port, shown at the end of the install. "direct" is a port of its own without nginx. Blank means no web page.
- **Users**: one instance per user, set up by `box adduser` and removed by `box deluser`.
- **Off nginx**: what `box remove nginx` does to the app. "own port": back on its own port, open to the network, with a warning that passwords then cross it unencrypted (btsync: back on `https://<server>:8888/gui/` with Resilio's self-signed certificate). "removed": removed with nginx (Organizr's files are moved to `/root/organizr-saved`). "unreachable": keeps running on 127.0.0.1 and says it cannot be reached without nginx. "snakeoil": back on the self-signed certificate of `ssl-cert`, with a warning, when it used the Let's Encrypt one. Blank: nothing specific, the app is no longer reachable through the site.

| App | Web | Install | Upgrade | Remove | Test | chpasswd | Users | Off nginx | Arch | Env | Notes |
|---|---|---|---|---|---|---|---|---|---|---|---|
| autobrr | `/autobrr/` | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | own port | amd64, arm64 | `AUTOBRR_PURGE` | off nginx at the root of its port (baseUrl set to "/"), back to `/autobrr/` with `box install nginx`; test: fails when a user with `~/.config/autobrr/config.toml` has `autobrr@<user>` not enabled or not active; queried at its base path; box remove asks before deleting every user's `~/.config/autobrr` (default no); a reinstall over it uses it again, with the user's current password |
| bazarr | `/bazarr/` | ☐ | — | ☐ | ☐ | ☐ | | own port | amd64, arm64 | `BAZARR_PURGE` | Links to Sonarr and Radarr when installed; its own basic login (the master's), which nginx passes on: one prompt; test: 401 without it on port 6767, at its `base_url` (`/bazarr/` behind nginx and after `box remove nginx`); box remove asks before deleting `/opt/bazarr/data` (default no); a reinstall moves it into the new release and keeps its settings |
| btsync | port 8888 | ☐ | — | ☐ | ☐ | ☐ | | own port | | `BTSYNC_PURGE` | Unit `resilio-sync`; behind nginx, its own server block on 8888 with the site's certificate and the master's site password, the web UI on 127.0.0.1; without nginx the web UI itself on `https://<server address>:8888` (Resilio's self-signed certificate); the master's login set in `/etc/resilio-sync/config.json`: one prompt for both; test: the port, and `https://127.0.0.1:8888/gui/` with the master's login behind nginx; `box remove` asks before deleting `~/.config/resilio-sync` |
| calibre | | ☐ | ☐ | ☐ | ☐ | | | | | `CALIBRE_LIBRARY_*` | Command-line tools; needed by calibrecs and calibreweb; test: `calibredb` runs, the library has `metadata.db` (not checked after `CALIBRE_LIBRARY_SKIP=true`; a missing library folder only warns) |
| calibrecs | `/calibrecs/` | ☐ | — | ☐ | ☐ | ☐ | | own port | | `CALIBRE_LIBRARY_*`, `CALIBRECS_PURGE` | Needs calibre; its own login (the master's, `~/.config/calibrecs/server-users.sqlite`), basic behind nginx, which asks the master's site password and passes it on: one prompt; test: 401 without it on `ajax/library-info`, port 8089 (under `/calibrecs/` behind nginx): its index page answers without it; box remove asks before deleting `~/.config/calibrecs` (default no) |
| calibreweb | `/calibreweb/` | ☐ | — | ☐ | gen. | ☐ | | own port | amd64, arm64 | `CALIBRE_LIBRARY_*`, `CALIBREWEB_INSTALL_CALIBRE`, `CALIBREWEB_PURGE` | Needs calibre (asks to install it when neither Calibre nor the library exists, default yes); no site password; its login is `admin` with the master's password, which `box chpasswd <master>` changes only while it is still the old one (else it warns); off nginx stays on 127.0.0.1 while its admin has admin123 or the check fails; box remove takes back the `box media-access` entries recorded since this version; box remove asks before deleting its users, shelves and settings (`app.db`, kept root's in `/opt/calibreweb-app.db.kept`) (default no); a reinstall uses it again |
| decluttarr | | ☐ | ☐ | ☐ | ☐ | | | | | `DECLUTTARR_PURGE` | No web page; needs Sonarr, Radarr, Lidarr or Sportarr; starts in test run (removes nothing); `box remove` asks before deleting `~/.config/decluttarr` |
| deluge | `/deluge/` | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | own port | | `DELUGE_VERSION`, `LIBTORRENT_REBUILD`, `DELUGE_PURGE` | Asks which version; also test `box test delugeweb`; `box remove delugeweb` refuses (non-zero) and points to `box remove deluge`, which deletes both locks; off nginx its own port is HTTPS with a self-signed certificate; test: fails when a user with `~/.config/deluge/core.conf` has `deluged@<user>` not enabled; box remove asks before deleting every user's `~/.config/deluge` and `~/dwatch` (default no); a reinstall writes new settings |
| dispatcharr | port | ☐ | ☐ | ☐ | ☐ | ☐ | | unreachable | amd64, arm64 | `DISPATCHARR_PURGE` | Needs nginx; PostgreSQL and Redis; about 1.5 GB of free RAM to build; box remove asks before deleting its database, recordings and files (default no); test: 401 without its login on `/api/channels/channels/` of its port (asked as `nobody`) |
| duckdns | | ☐ | — | ☐ | ☐ | | | | | `DUCKDNS_*` | Needs a DuckDNS token; a refused token leaves no `/opt/duckdns` and no cron job; the test reads DuckDNS's last answer in `/opt/duckdns/duck.log` |
| emby | `/emby/` | ☐ | ☐ | ☐ | ☐ | ☐ | | | amd64, arm64 | `EMBY_PURGE`, `EMBY_DISABLE_OTHER` | Unit `emby-server`; no site password, its own login; admin is the master; chpasswd only warns; stops Jellyfin; box remove takes back the `box media-access` entries recorded since this version; box remove asks before deleting `/var/lib/emby` (default no) |
| ffmpeg | | ☐ | — | ☐ | ☐ | | | | | | Refuses to be removed while ruTorrent, Navidrome, Dispatcharr, Superstation or Bazarr is installed |
| filebrowserquantum | `/filebrowserquantum/` | ☐ | ☐ | ☐ | ☐ | ☐ | | own port | amd64, arm64 | `FILEBROWSERQUANTUM_PURGE` | box remove asks before deleting `~/.config/filebrowserquantum` (default no); a reinstall writes a new `config.yaml` |
| flood | `/flood/` | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | own port | | `FLOOD_PURGE` | Unit `flood@<user>`; needs a torrent client; its account (the user's swizzin login, admin, rTorrent socket) made at install and `box adduser` (when it cannot be made, that user's Flood is stopped, and disabled at install); without nginx (install, `box adduser`, `box upgrade`, `box remove nginx`) at the root of each user's port, on every address only once every user has their Flood account, else all stay on 127.0.0.1 with a warning; each user's port in the root-owned drop-in `/etc/systemd/system/flood@<user>.service.d/swizzin-port.conf`, which `box deluser` deletes; an install from before it: the manual steps in the CHANGELOG (not remove and install again: `box remove flood` answered yes deletes every user's Flood settings); test: fails when a user with that file has `flood@<user>` not enabled; box remove asks before deleting every user's `~/.config/flood` (default no) |
| gotify | `/gotify/` | ☐ | ☐ | ☐ | ☐ | ☐ | | own port | amd64, arm64 | `GOTIFY_PURGE` | box remove asks before deleting `~/.config/gotify` (default no) |
| jackett | `/jackett/` | ☐ | — | ☐ | ☐ | ☐ | | own port | amd64, arm64 | `JACKETT_PURGE` | Unit `jackett@<master>`; admin password the master's; on 127.0.0.1 behind nginx; box remove asks before deleting `~/.config/Jackett` (default no); a reinstall gives it a new API key |
| jellyfin | `/jellyfin/` | ☐ | — | ☐ | ☐ | ☐ | | own port | amd64, arm64 | `JELLYFIN_PURGE`, `JELLYFIN_DISABLE_OTHER` | Stops Emby; admin is the master; chpasswd only warns; off nginx `https://<server>:8920/jellyfin/` (and plain `http://<server>:8096/jellyfin/`) once the wizard is done, else stays on 127.0.0.1; box remove takes back the `box media-access` entries recorded since this version; box remove asks before deleting `/var/lib/jellyfin` and `/etc/jellyfin` (default no); answered no, `jellyfin-server` stays in dpkg `rc` state, since its purge deletes the library and the jellyfin account, the other jellyfin packages are purged; behind nginx `127.0.0.1` is in `KnownProxies` of `/etc/jellyfin/network.xml`, next to the admin's own, taken out when `box remove nginx` opens it |
| jfago | `/jfa-go/` | ☐ | — | ☐ | ☐ | | | own port | amd64, arm64 | `JFAGO_PURGE` | Needs Jellyfin or Emby. Its setup page asks no login and only answers at the root: with nginx, jfa-go is on 127.0.0.1 only, the setup through `ssh -L 8056:127.0.0.1:8056`, "Reverse Proxy subfolder" set to `/jfa-go`; without nginx, on port 8056. `box test` skips the nginx check until the setup is done; `box remove nginx` keeps it on 127.0.0.1 until then; box remove asks before deleting `/opt/jfago` and the `jfago` account (default no) |
| kavita | `/kavita/` | ☐ | ☐ | ☐ | ☐ | ☐ | | own port | amd64, arm64 | `KAVITA_PURGE` | Admin is the master; chpasswd only warns; box remove asks before deleting `/opt/kavita/config` (default no); a reinstall over it keeps the master as admin |
| komga | `/komga/` | ☐ | ☐ | ☐ | ☐ | ☐ | | own port | | `KOMGA_PURGE` | Java; admin is the master (`<master>@swizzin.local`); chpasswd only warns; box remove asks before deleting `~/.config/komga` (default no) |
| letsencrypt | | ☐ | — | — | gen. | | | | | `LE_*` | Needs a real domain name; no remove script; renews the certificate of the apps on their own HTTPS port (btsync, dispatcharr, listenarr, seerr, superstation, uptimekuma, swizdash); creates no lock, so `box test` runs only when named, and the generic test fails; `box remove nginx` stops its renewals (acme.sh goes when it renews nothing else): `box install nginx`, then `box install letsencrypt` asks again |
| librespeed | `/librespeed/` | ☐ | ☐ | ☐ | ☐ | | | | | | Needs nginx; site password in front; installs the latest release |
| lidarr | `/lidarr/` | ☐ | — | ☐ | ☐ | ☐ | | own port | amd64, arm64 | `LIDARR_PURGE` | Upgrades itself from its UI; its own login and the site password are the master's; test: 401 without it, the page through nginx; box remove asks before deleting `~/.config/Lidarr` (default no) |
| listenarr | port | ☐ | ☐ | ☐ | ☐ | ☐ | | own port | amd64 only | `LISTENARR_PURGE` | Behind the site password; `/api/` with its API key; box remove asks before deleting `~/.config/listenarr` (default no) |
| lounge | `/irc/` | ☐ | ☐ | ☐ | ☐ | ☐ | | own port | | `LOUNGE_PURGE` | The Lounge, runs as the `lounge` system account; only the master has an account, behind the master's site password; off nginx on port 9000 with its own login; box remove asks before deleting `/opt/lounge` and the `lounge` account (default no); a reinstall writes a new `config.js` |
| maintainerr | `/maintainerr/` | ☐ | ☐ | ☐ | ☐ | | | unreachable | amd64, arm64 | `MAINTAINERR_PURGE` | Needs nginx; no login of its own, the site password only (its API too); listens on `/run/maintainerr/http.sock`, which only the master and www-data can open (another account: permission denied); test: 401 without it through nginx; about 2.5 GB of free RAM to build; box remove asks before deleting `~/.config/maintainerr` (default no) |
| medusa | `/medusa/` | ☐ | — | ☐ | ☐ | ☐ | | own port | | `MEDUSA_DISABLE_OTHER`, `MEDUSA_PURGE` | Stops SickChill and SickGear; its own login page (the master's) after the site password; `/opt/medusa` mode 700; box remove asks before deleting `/opt/medusa`, the whole checkout (default no) |
| mylar | `/mylar/` | ☐ | ☐ | ☐ | ☐ | ☐ | | own port | | `MYLAR_PURGE` | Its own basic login (the master's), which nginx passes on: one prompt; box remove asks before deleting `~/.config/mylar` (default no); a reinstall writes a new `config.ini` |
| navidrome | `/navidrome/` | ☐ | ☐ | ☐ | ☐ | ☐ | | own port | amd64, arm64 | `NAVIDROME_PURGE` | Uses ffmpeg when installed; admin is the master; chpasswd only warns. Install exits 1 (lock kept, Navidrome closed) when the master could not be made admin; box remove asks before deleting `~/.config/navidrome` (default no); a reinstall over it keeps the master as admin |
| netdata | `/netdata/` | ☐ | — | ☐ | gen. | | | unreachable | | | Needs nginx; no login of its own, the site password only; listens on 127.0.0.1 only |
| netronome | `/netronome/` | ☐ | ☐ | ☐ | ☐ | ☐ | | own port | amd64, arm64 | `NETRONOME_PURGE` | Unit `netronome@<master>`, the master's only, behind the master's site password; off nginx at `/netronome/` on its port; test: `netronome@<master>` enabled and active, queried at its base path, 401 without its login on its port (asked as `nobody`); box remove asks before deleting `~/.config/netronome` (default no); a reinstall over it uses it again, with the master's current password |
| nextcloud | `/nextcloud/` | ☐ | — | ☐ | ☐ | ☐ | | unreachable | | `NEXTCLOUD_*`, `NEXTCLOUD_PURGE` | Needs nginx; database; set up by the install, the master as admin; chpasswd only warns; the test reads `status.php` without the site password. Install stops at once on a nextcloud database or user already in MariaDB; remove drops them, even with `NEXTCLOUD_REMOVE_MARIADB=yes`. `box remove nginx` keeps PHP and saves its nginx config in `/root/nextcloud.nginx.conf`, which `box install nginx` puts back; remove without a terminal needs `NEXTCLOUD_MYSQL_ROOT_PASSWORD` or `NEXTCLOUD_REMOVE_MARIADB=yes`, else stops and removes nothing; box remove asks first (default no): no keeps Nextcloud, its files and database (the remove script exits 10; `box remove` goes on with the other apps, then exits 10) |
| nginx | site | ☐ | ☐ | ☐ | ☐ | | | | | `apache2` (setup) | `box upgrade nginx` resets its config, but keeps files in `/etc/nginx/conf.d` other than the apps' per-user upstreams and writes `swizzin.gzip.conf` again; see `box remove nginx` above |
| notifiarr | `/notifiarr/` | ☐ | ☐ | ☐ | ☐ | ☐ | | own port | amd64, arm64 | `NOTIFIARR_API_KEY`, `NOTIFIARR_PURGE` | Needs a notifiarr.com API key; box remove asks before deleting `~/.config/notifiarr` (default no) |
| nzbget | `/nzbget/` | ☐ | ☐ | ☐ | ☐ | | | own port | | `NZBGET_PURGE` | Unit `nzbget@<master>`, the master's only, behind the master's site password; NZBGet has a random password (ControlPassword in `~/nzbget/nzbget.conf`), sent by nginx after the site password; test: `nzbget@<master>` enabled and active, 401 without its password on its port; box remove asks before deleting `~/nzbget` (default no; answered yes, the downloads still stay); a reinstall puts back the kept `nzbget.conf` and its login |
| nzbhydra | `/nzbhydra/` | ☐ | ☐ | ☐ | ☐ | ☐ | | own port | amd64, arm64 | `NZBHYDRA_PURGE` | Java; its own basic login (the master's) on every area, which nginx passes on: one prompt; test: 401 without it on port 5076, at its `urlBase` (`/nzbhydra/` behind nginx and after `box remove nginx`); box remove asks before deleting `~/.config/nzbhydra2` (default no); a reinstall leaves the master as its only login |
| ombi | `/ombi/` | ☐ | ☐ | ☐ | gen. | ☐ | | own port | amd64, arm64 | `OMBI_PURGE` | Installs from its GitHub release on every OS; admin is the master; chpasswd only warns; box remove keeps `/etc/Ombi` and the `ombi` account unless answered yes (`OMBI_PURGE`) |
| organizr | `/organizr/` | ☐ | — | ☐ | ☐ | ☐ | | removed | | `ORGANIZR_PURGE` | Needs nginx; no service, PHP-FPM serves it; master only: its admin is the master, always behind the master's site password; `box chpasswd <master>` changes the admin's password once its setup is done; `box remove nginx` moves its files to `/root/organizr-saved`; test fails while its setup page is open; box remove asks first (default no): no keeps Organizr, its users and database (the remove script exits 10; `box remove` goes on with the other apps, then exits 10) |
| plex | direct 32400 | ☐ | ☐ | ☐ | ☐ | | | | | `PLEX_CLAIM`, `PLEX_PURGE` | Claim the server at the first login; box remove takes back the `box media-access` entries recorded since this version; box remove asks before deleting `/var/lib/plexmediaserver` (default no) |
| prowlarr | `/prowlarr/` | ☐ | — | ☐ | ☐ | ☐ | | own port | amd64, arm64 | `PROWLARR_PURGE` | Upgrades itself from its UI; API with its key, no site password; its own login and the site password are the master's; test: 401 without it, the page through nginx; box remove asks before deleting `~/.config/Prowlarr` (default no) |
| qbittorrent | `/qbittorrent/` | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | own port | | `QBITTORRENT_VERSION`, `LIBTORRENT_REBUILD`, `QBITTORRENT_PURGE` | Asks which version; the web UI port is not forwarded by UPnP (`WebUI\UseUPnP=false`); test: fails when a user with `~/.config/qBittorrent/qBittorrent.conf` has `qbittorrent@<user>` not enabled; box remove asks before deleting every user's `~/.config/qBittorrent` (default no); a reinstall keeps the torrents and writes new settings |
| quassel | direct 4242 | ☐ | — | ☐ | ☐ | ☐ | | | | `QUASSEL_PURGE` | Unit `quasselcore`; test with a Quassel client; core set up with the master's account; box remove asks before deleting `/var/lib/quassel` (default no) |
| qui | `/qui/` | ☐ | ☐ | ☐ | ☐ | ☐ | ☐ | own port | amd64, arm64 | `QUI_PURGE` | A user whose password has a space is skipped with a warning, qui not started for them (qui reads it from stdin as one word); off nginx at `/qui/` on its port; test: fails when a user with `~/.config/qui/config.toml` has `qui@<user>` not enabled or not active; queried at its base path; box remove asks before deleting every user's `~/.config/qui` (default no); a reinstall over it uses it again, with the user's current password |
| quota | | ☐ | — | ☐ | ☐ | | | | | `QUOTA_MOUNT`, `QUOTA_SIZE` | Disk quotas per user, on `/` or `/home` (ext4); needs the kernel's `quota_v2` module (Ubuntu: `linux-modules-extra-$(uname -r)` when it is there; without it the install stops, `/etc/fstab` unchanged); test: user quotas on for the chosen mount (`quotaon -pu`); with quota installed, `box adduser` sets the new user's size from `QUOTA_SIZE`, asks it at a terminal, else sets none (`max`); `box remove quota` turns quotas off, deletes `aquota.user` and leaves `/etc/fstab` as before the install |
| radarr | `/radarr/` | ☐ | — | ☐ | ☐ | ☐ | | own port | amd64, arm64 | `RADARR_PURGE` | Upgrades itself from its UI; API and calendar feed with its key, no site password; its own login and the site password are the master's; test: 401 without it, the page through nginx; box remove asks before deleting `~/.config/Radarr` (default no) |
| rclone | | ☐ | ☐ | ☐ | ☐ | | | | amd64, arm64 | `RCLONE_ALLOW_OTHER` | Mount `rclone@<master>`, the master's only, enabled by hand once the master has a `gdrive` remote; the binary stays usable by every user; `box upgrade rclone` restarts the running mounts; test: fails when the master has a `[gdrive]` remote and `rclone@<master>` is not enabled |
| requestrr | `/requestrr/` | ☐ | ☐ | ☐ | ☐ | ☐ | | own port | amd64, arm64 | `REQUESTRR_PURGE` | Its own login only, no site password; box remove asks before deleting `~/.config/requestrr` (default no) |
| rtorrent | | ☐ | ☐ | ☐ | ☐ | | ☐ | | | `RTORRENT_VERSION`, `RTORRENT_REMOVE_CONFIRM` | Asks which version; unit `rtorrent@<user>`, set up for every user at install and by `box adduser`; `box remove rtorrent` also removes ruTorrent and Flood (asks first, default yes; no keeps all three: the remove script exits 10, `box remove` goes on with the other apps, then exits 10); test: fails when a user with `~/.rtorrent.rc` has `rtorrent@<user>` not enabled |
| rutorrent | `/rutorrent/` | ☐ | ☐ | ☐ | ☐ | | ☐ | removed | | `RUTORRENT_PURGE` | Needs nginx and rtorrent; also `box rtx`; `box test` fails when ruTorrent cannot reach the rTorrent of a user (rtorrent or php-fpm stopped); box remove (also through `box remove rtorrent` or `box remove nginx`) asks before deleting the users' settings and share links (default no): kept in `/root/rutorrent-profiles.kept` with the share key, a reinstall puts them back and old share links open again |
| sabnzbd | `/sabnzbd/` | ☐ | ☐ | ☐ | gen. | ☐ | | own port | | `SABNZBD_PURGE` | Its own login (the master's) after the site password; box remove asks before deleting `~/.config/sabnzbd` (default no); a reinstall writes a new `sabnzbd.ini` |
| seerr | port | ☐ | ☐ | ☐ | ☐ | | | unreachable | amd64, arm64 | `SEERR_PURGE` | Needs nginx; the site password until its setup is done (local accounts reach 127.0.0.1 directly), then its own login only (Plex, Jellyfin or Emby accounts); about 2.5 GB of free RAM to build; box remove asks before deleting its users, requests and settings (default no) |
| shellinabox | `/shell/` | ☐ | — | ☐ | ☐ | | | own port | | | Web terminal on port 4200 |
| shinkro | `/shinkro/` | ☐ | ☐ | ☐ | ☐ | ☐ | | own port | amd64, arm64 | `SHINKRO_PURGE` | Unit `shinkro@<master>`, the master's only, behind the master's site password; password written as an argon2id hash into `shinkro.db` (`argon2` package, installed by the install, removed with shinkro when it brought it); off nginx at `/shinkro/` on its port; test: `shinkro@<master>` enabled and active, queried at its base path, 403 without its login on its port (asked as `nobody`); box remove asks before deleting `~/.config/shinkro` (default no); a reinstall over it keeps its encryption key, with the master's current password |
| sickchill | `/sickchill/` | ☐ | — | ☐ | ☐ | ☐ | | own port | | `SICKCHILL_DISABLE_OTHER`, `SICKCHILL_PURGE` | Stops Medusa and SickGear; its own login (the master's), which nginx passes on: one prompt; `/opt/sickchill` mode 700; box remove asks before deleting `/opt/sickchill`, the whole checkout (default no) |
| sickgear | `/sickgear/` | ☐ | — | ☐ | ☐ | ☐ | | own port | | `SICKGEAR_DISABLE_OTHER`, `SICKGEAR_PURGE` | Stops Medusa and SickChill; its own login page (the master's) after the site password, which answers 401: the test checks that `/sickgear/` through nginx answers 2xx/3xx; `/opt/sickgear` mode 700; box remove asks before deleting `/opt/sickgear`, the whole checkout (default no) |
| sonarr | `/sonarr/` | ☐ | — | ☐ | ☐ | ☐ | | own port | amd64, arm64 | `SONARR_PURGE` | Upgrades itself from its UI; API and calendar feed with its key, no site password; its own login and the site password are the master's; test: 401 without it, the page through nginx; box remove asks before deleting `~/.config/Sonarr` (default no) |
| sportarr | `/sportarr/` | ☐ | ☐ | ☐ | ☐ | ☐ | | own port | amd64, arm64 | `SPORTARR_PURGE` | API with its key; IPTV paths keep the site password; box remove asks before deleting `~/.config/sportarr` (default no); a reinstall writes a new `config.xml` (new API key) |
| superstation | port | ☐ | ☐ | ☐ | ☐ | ☐ | | own port | | `SUPERSTATION_PURGE` | box remove asks before deleting its profiles, lists and recordings (default no); test: 401 without its login on `/api/config` of its port (asked as `nobody`) |
| swizdash | port 8444 | ☐ | ☐ | ☐ | ☐ | | | unreachable | | `SWIZDASH_PURGE` | Needs nginx; Install buttons come from its catalog. Every user logs in: the master sees everything, another user only their own apps, torrents and quota; box remove asks before deleting its job history `/var/lib/swizdash` (default no); a reinstall shows it again |
| syncthing | `/syncthing/` | ☐ | ☐ | ☐ | ☐ | ☐ | | own port | | `SYNCTHING_PURGE` | The master's only, another user's enabled by hand: `box deluser` stops and disables `syncthing@<user>`; `box upgrade syncthing` upgrades it from its stable-v2 apt channel; not in `--all`; its web page asks for the master's login (nginx passes it on); off nginx on `http://<server>:8384/` with its own login, stays on 127.0.0.1 while it has none; box remove asks before deleting `~/.local/state/syncthing` and `~/.config/syncthing` of the users it ran for (default no), their synced folders stay |
| tailscale | | ☐ | — | ☐ | ☐ | | | | amd64, arm64 | `TAILSCALE_AUTHKEY`, `TAILSCALE_PURGE` | VPN; unit `tailscaled`; apt updates it; without the key, the install starts no login: run `tailscale up --reset --accept-dns=false` over SSH (needed after a dashboard install too); the test fails until the server is logged in and up; box remove asks before logging out and deleting `/var/lib/tailscale` (default no: no logout, package removed not purged); a reinstall over the kept state is up without a login |
| tautulli | `/tautulli/` | ☐ | — | ☐ | gen. | ☐ | | own port | | `TAUTULLI_PURGE` | Needs Plex to be useful; no site password, its own login (the master's); runs on the system Python; box remove asks before deleting `/opt/tautulli`, the whole checkout, and the `tautulli` account (default no) |
| transfersh | `/transfersh/` | ☐ | ☐ | ☐ | ☐ | | | unreachable | amd64, arm64 | `TRANSFERSH_PURGE` | Needs nginx |
| transmission | `/transmission/` | ☐ | — | ☐ | ☐ | ☐ | ☐ | own port | | `TRANSMISSION_PURGE`, `TRANSMISSION_SOURCE` | Unit `transmission@<user>`; asks Repo or PPA on Ubuntu 24.04/26.04 only; test: fails when a user with `~/.config/transmission-daemon/settings.json` has `transmission@<user>` not enabled; box remove deletes `settings.json` and asks before deleting the rest of `~/.config/transmission-daemon` (default no), `~/transmission` stays |
| uptimekuma | port | ☐ | ☐ | ☐ | ☐ | ☐ | | own port | | `UPTIMEKUMA_PURGE` | box remove asks before deleting `~/.config/uptimekuma` (default no); test: 401 without its login on `/metrics` of its port (asked as `nobody`), which opens once "Disable Auth" is ticked |
| vsftpd | FTP 21 | ☐ | — | ☐ | ☐ | | | snakeoil | | | Test with an FTP client and the user's login; TLS 1.0 refused (`ssl_tlsv1=NO`); box remove purges the vsftpd package and drops its acme.sh post-hook; with a Let's Encrypt certificate, `box remove nginx` puts it back on the snakeoil certificate (FTPS still works, with a warning) and drops the post-hook, `box install letsencrypt` gives the certificate back |
| webmin | `/webmin/` | ☐ | — | ☐ | gen. | | | own port | | | off nginx https on port 10000, login: any account with sudo |
| wireguard | | ☐ | — | ☐ | ☐ | | ☐ | | | `WIREGUARD_INTERFACE`, `WIREGUARD_PURGE` | VPN; one config per user, unit `wg-quick@wg<uid>`, UDP port 50000 + uid (a user with a uid outside 1000-15535 gets an error and no tunnel); test: fails when a user with `/etc/wireguard/wg<uid>.conf` has `wg-quick@wg<uid>` not enabled; a failed install takes back only what it added (packages, tunnels, IP forwarding); remove deletes only swizzin's `wg<uid>.conf`, and the packages and folder its install added (recorded in swizdb `wireguard/*`): an older install keeps its packages; box remove asks before deleting every user's `~/.wireguard` (default no); a reinstall uses the kept keys, the client config stays valid |
| x2go | | ☐ | — | ☐ | ☐ | | | | | | Remote desktop over SSH; test with an X2Go client; unit `x2goserver` |
| znc | direct | ☐ | — | ☐ | ☐ | ☐ | | | | `ZNC_PORT`, `ZNC_PURGE` | IRC bouncer, run as the `znc` account (no login shell); admin is the master on an unattended install (interactive: whoever `znc --makeconf` names); chpasswd only warns; test with an IRC client; keeps its copy of the Let's Encrypt certificate after `box remove nginx`, which warns it is no longer renewed; box remove asks before deleting `/home/znc/.znc` and the `znc` account (default no); a reinstall uses its config, no `--makeconf` |

## Removed applications

None has a remove script left.

- [ ] `box install <app>` answers "Package <app> not found" (with a hint for filebrowser, homepage, rapidleech and xmrig) and exits with `1`.

## Commands that are not about one app

| Command | What to check |
|---|---|
| `box update` | Ends with `0`; a second run changes nothing and shows no warning. Run it on a server installed with an older version, not only a fresh one |
| `box upgrade --all` | See `box upgrade` above |
| `box list` | Lists every app of the matrix, each with its description (none shows "Description missing") |
| `box test` (no app) | Tests every installed app; a lock left by an app box no longer has (neither test nor install script, such as `/install/.dev.lock`) is skipped; the log path is shown at the end |
| `sudo box fix-downloads <user>` | Run by the user: a file moved into their download folders opens from the web again |
| `box media-access <app> <folder>` | Plex, Emby, Jellyfin or Calibre-Web can read that folder and what is added later, and nothing else in the home |
| `box status [--refresh]` | With a few apps, one per-user (two users): one row per installed app, the per-user app as `2/2 up`; `systemctl stop sonarr`: its row says `inactive`, a problem names it and the exit code is `1`; started again and every app active, no failed unit, disks under 90 %: "No problem found" and `0`. After `box test sonarr`, its row shows `pass` and the date; a failed test shows `fail` and is a problem. Behind nginx the web column shows the app's path (`/sonarr`), an app on its own HTTPS port `:<port>`, without nginx the port the app listens on. With swizdash: `box status --refresh` fills the versions (a newer release as `1.2 -> 1.3`), a second `box status` within 6 hours shows the same without any network call (`ip link set <iface> down` on a VM console, or block outgoing traffic: it still answers at once). `box status extra` exits `2` |
| `box logs <app> [<user>] [-f] [-n <lines>]` | `box logs sonarr` shows the last 100 lines of `sonarr`'s journal; `box logs qbittorrent` those of every user's `qbittorrent@<user>`, `box logs qbittorrent <user>` only theirs; `box logs deluge` both `deluged@` and `deluge-web@`; `box logs emby` the journal of `emby-server`, `box logs wireguard <user>` that of `wg-quick@wg<uid>`. `-f` follows, `-n 5` shows 5 lines. With swizdash, `box logs bazarr` first names `/opt/bazarr/data/log/bazarr.log`. `box logs ffmpeg` (no service), `box logs notinstalled`, `box logs sonarr <user>` (one instance) and `box logs qbittorrent nosuchuser` fail with a message and exit `1` |
| `box rtx` | Offers only the ruTorrent plugins actually installed; refuses other names with a non-zero exit, and `pausewebui` or the Agent34, Agent46 and FlatUI themes with the reason |
| `box uninstall` | On a throwaway server with several apps, Let's Encrypt and a second user: every app is removed (nginx last), then `/etc/swizzin`, `/install`, `/root/logs`, `/var/lib/swizzin`, `/etc/htpasswd*`, the `/root/*.info` files, the swizzin sudoers files, the BBR sysctl file, the `DefaultLimitNOFILE` line, the box completion and the PATH line of `/root/.bashrc` are gone, and acme.sh too when it renewed only swizzin's certificate. The users and their files stay, ssh, sudo and cron still work. `box uninstall </dev/null` refuses, so does a run from Shell In A Box or Webmin's terminal; a removal that fails stops it before nginx and swizzin are removed, the app still on 127.0.0.1; a second run then finishes |

## Checks at the end of each session

- [ ] `nginx -t` passes.
- [ ] `systemctl --failed` is empty.
- [ ] `visudo -cq` passes.
- [ ] No password in `/root/logs/*.log`.

## Keeping this page current

The matrix follows the scripts in `scripts/{install,upgrade,remove,nginx,tests}`, the app lists of `box chpasswd`, `box adduser` and `box deluser`, the skip list of `box upgrade --all` (`scripts/box`) and the blocks of `scripts/remove/nginx.sh`. A change to any of them updates this page in the same PR: the full list of triggers is under "Test matrix" in `CLAUDE.md`. A removed application moves to "Removed applications" while its remove script exists.
