# Changelog

## Unreleased

### Security
- swizdash 0.1.38 (`box update`, then `box upgrade swizdash`): before the dashboard reads one of your apps with a user’s password or API key, it checks more strictly that the port is held by that user’s own program.
- rTorrent and its libtorrent 0.16.32 replace 0.16.31 in the version menu: anyone on the DHT network could stop an rTorrent 0.16.30 or 0.16.31 that uses it. `RTORRENT_VERSION=0.16.31` is now refused. Servers on one of these two: `box update`, then `RTORRENT_VERSION=0.16.32 box upgrade rtorrent`, which compiles it and restarts each rTorrent. It first upgrades a ruTorrent older than 5.3.30, whose settings show DHT off while it runs.
- The checks of who listens on an app's local port are stricter: the rules that keep other local accounts from answering in place of an app, and the check made before an install sends the master's password to an app. A program another user starts is no longer taken for the app's in some cases. Existing servers: `box update` applies it. A service of your own behind nginx that runs as a regular account needs that account in its unit (`User=`), else its port has no rule: `box update` writes its name in swizzin's log.
- The passwords of ZNC, Quassel and Deluge can no longer be tried without limit from the Internet. ZNC and Quassel listen there themselves, and so do Deluge's web interface without nginx and its daemon with remote connections allowed. Most of these passwords also open SSH. Five wrong ones in 10 minutes now ban the address, or its /64 over IPv6, from the app's ports for 1 hour, never from SSH: `fail2ban-client set swizzin-znc unbanip <address>` lifts a ban (`swizzin-quassel`, `swizzin-deluge`). Existing servers: `box upgrade deluge`; for the other two, `box remove <app>` (answer no: its settings stay), then `box install <app>`. The daemon of a Deluge older than 2.2 (the distribution's, on Debian 12 and Ubuntu 24.04) does not log these tries, so nothing limits them there: `box` says so when a user allows remote connections.
- **Without nginx, Transmission now listens on 127.0.0.1 only.** Nothing limits the tries on its password, which also opens SSH, and it does not log them. The install and `box remove nginx` print the `ssh -L` command that reaches it. To open it to every address as before: `TRANSMISSION_REMOTE=yes box install transmission`, `box adduser` or `box remove nginx`. A Transmission already open stays as it is until then.
- The passwords and tokens of a `setup.sh --env` file (Cloudflare, DuckDNS, Plex, MariaDB) no longer reach the packages that npm, pip, uv and gem download and run while an app is installed: any of them could read them.
- A `box` command that reads a settings file of a user or of an app now gives up after 5 seconds. A special file (a FIFO) in its place held the command for good, and every other `box` command with it; only `box update` was protected. Files of Tautulli, Mylar, NZBHydra, Jellyfin, Emby, jfa-go, ZNC, Quassel, Komga, Gotify and Nextcloud that root read itself are read as the app's account, so a link planted there no longer shows root a system file.
- `box update` keeps Deluge, qBittorrent, Transmission, Flood, autobrr and qui, installed before this protection, away from the user's `~/.ssh` and `~/.gnupg`, as it did rTorrent. It applies at their next start: `systemctl restart transmission@<user>` for example. A script they run that needs an SSH key: see below.
- Navidrome writes nowhere but in its own folder, `~/.config/navidrome`: someone who got into it could change the master's other files. It still reads the music wherever it is. New installs only: for an existing one, `box remove navidrome` (answer no: its data stays), then `box install navidrome`. With a `DataFolder`, `CacheFolder` or backup folder of yours elsewhere, first add it with `systemctl edit navidrome`: `[Service]` and `ReadWritePaths=<folder>`.
- The master's password no longer reaches nginx's logs through Navidrome: some of its phone apps send it in the address, and it is also the SSH one. Give these apps the `https://` address: over `http://` it crosses the network in clear. nginx keeps no access log for `/navidrome/` any more. Existing servers: `box upgrade nginx`. If you use such an app, change the password (`box chpasswd`, then in Navidrome): the old lines stay in `/var/log/nginx` until their rotation deletes them.
- The passwords of Dispatcharr's players no longer reach nginx's logs: some players put theirs in the address, in forms the filter did not know, and nginx's error lines named it too. nginx keeps no access log for Dispatcharr's address any more, and only its gravest errors. Existing servers: `box upgrade nginx`; the old lines go with the rotation of the logs (`/var/log/nginx`), and `box chpasswd` does not change these passwords, Dispatcharr's Users page does. Dispatcharr's own log (`journalctl -u dispatcharr`, root's) still names the address of a refused request.
- nginx's `access.log` no longer keeps the API keys that clients put in an address (`?apikey=`, `?token=`, a long random part of the path, the addresses of a Kobo reader or of Kavita's OPDS): it shows `***` in place of what follows the `?`, or that part, for every app of swizzin's site and for those on a port of their own. Its other fields stay, for the tools that read it. `error.log`, which names the address too, keeps only its gravest lines for the apps and APIs that nginx opens without the site password. When one of these does not answer, look in `access.log` (502); the lines of nginx's limit on their logins are no longer in `error.log` either (429 in `access.log`). Your own sites, a log of your own, a format of your own or `access_log off` in `nginx.conf` stay as they are; one you add or remove later: run `box upgrade nginx`. Existing servers: `box upgrade nginx`; until then `box test nginx` fails, and the old lines go with the rotation of the logs.
- `box test quassel` fails while the Quassel core is not set up, and `box test btsync` when Resilio Sync asks for no login: whoever connects first takes them over, and the tests passed.
- The sockets of Maintainerr and of the PHP that nginx's apps share open to nginx's own account only, no longer to the group `www-data`: an admin may have put users in it, to edit web files. Existing servers: `box update` for PHP, `box upgrade maintainerr` for the other; until then `box test nginx` and `box test maintainerr` fail. A PHP site of yours that reaches `/run/php/php*-fpm.sock` from another account than nginx's needs a pool of its own. The socket of swizdash gets the same limit with version 0.1.37: `box upgrade swizdash`.
- Another account of the server can no longer take the port of Dispatcharr's Redis while it restarts, and receive its password, nor connect to it. `box update` applies it.
- A ruTorrent user could download another user's ruTorrent files through ruTorrent: the logins and cookies of their trackers, their RSS feeds, their uploaded torrents. **The ruTorrent of each user now runs as that user**, in a service of its own (`swizzin-rutorrent@<user>`), and no longer under one account that had access to everyone's: it reaches their own rTorrent, files and settings only, and the plugins that run commands do it as them. Each user has their own error log (`/var/log/rutorrent/errors-<user>.log`), and `box test rutorrent` checks it. Existing servers: `box update` moves them, and removes the `rutorrent` account with the access it had on the homes. **The public share links made before stop working**: make them again (they last 24 hours at most, unless you changed that limit). On a server with several ruTorrent users, change the tracker passwords and keys saved in ruTorrent. A web login you added yourself to `/etc/htpasswd`, without an account on the server, no longer opens ruTorrent (502). An nginx site of your own that used `/run/php-fpm-rutorrent.sock` must use `/run/swizzin-rutorrent/<user>.sock`. Each user's ruTorrent takes about 15 MB of memory. `~/.sessions`, which holds the `.torrent` files of rTorrent, is now closed to the other accounts: a tool that reads it (cross-seed, a backup) must run as the user.
- A flaw in the way `box` made a user's ruTorrent profile let a user connected to the server damage the server, or take it over. A new profile now stays closed to its user until it is whole. Existing servers: run `box update` before the next `box install rutorrent` or `box adduser`.
- `box deluser` also deletes the ruTorrent settings that `box remove rutorrent` kept for that user (tracker logins, cookies, RSS feeds), and `box install rutorrent` gives kept settings back to the user they belong to only. On a server with `/srv` and `/root` on different disks, the users can no longer change these settings while `box` moves them. Existing servers: run `box update` before the next `box install rutorrent`. A user deleted while ruTorrent was removed may still have a folder of their name in `/root/rutorrent-profiles.kept`, or in `/srv/rutorrent/share/users` when ruTorrent was installed again: delete it.
- A user connected to the server could become root when the admin removed ruTorrent, rTorrent or nginx and kept the users' ruTorrent settings, on a server with `/srv` and `/root` on the same disk. A session left open in their ruTorrent folder followed it to where root kept it, and could make root give them a system file. The same way of changing owners is gone from the installs of Bazarr and Dispatcharr.
- The master's password could be tried without nginx's limit, nor a ban, through the API of Bazarr and Sportarr, and of Prowlarr set to Basic. Existing servers: `box upgrade nginx`.
- One visitor's wrong passwords no longer lock everyone out of Navidrome: behind nginx, it counted every visitor as one. Another user of the server can no longer reach its local port either. Existing servers: `box update`, `box upgrade navidrome`, then `box upgrade nginx`.
- The Transmission PPA can only install Transmission's packages. When apt cannot read it, it is removed and Ubuntu's version is installed. Existing servers: remove Transmission, then install it again.
- A process left in an app's build folder can no longer make root change the mode of a file outside it.
- FileBrowser Quantum, which serves the master's whole home, can no longer open `~/.ssh` and `~/.gnupg`: someone who got into its session, or a flaw in it, could read the keys there or add one to `authorized_keys` and log in over SSH. The service makes both folders, empty, when they are missing, as it could otherwise create them itself. It also gets a `/tmp` of its own. This blocks direct access only: the rest of the home stays open to it, `~/.profile` and `~/.bashrc` included, which run at the next login. Existing servers: `box update` adds it, then `systemctl restart filebrowserquantum` applies it.
- The other services that run as a user can no longer open that user's `~/.ssh` and `~/.gnupg` directly either: autobrr, Bazarr, the Calibre content server, decluttarr, Deluge, Dispatcharr, Flood, Jackett, Kavita, Komga, Lidarr, Listenarr, Maintainerr, Medusa, Mylar, Navidrome, Netronome, Notifiarr, NZBGet, NZBHydra, Prowlarr, qBittorrent, qui, Radarr, Requestrr, Resilio Sync, rTorrent, SABnzbd, Seerr, shinkro, SickChill, SickGear, Sonarr, Sportarr, Superstation, Syncthing, transfer.sh, Transmission and Uptime Kuma. rclone and Shell In A Box keep access. If you sync your whole home with Syncthing or Resilio Sync, add both folders to its ignore list: it sees them as closed folders. **A script such an app runs for you (at the end of a download, for example) can no longer use your SSH key**, for `rsync` or `scp` to another machine: to allow it again, `systemctl edit <unit>`, add `[Service]` and an empty `InaccessiblePaths=` line, then restart the app. Existing servers: `box update` adds it to the torrent clients, autobrr and qui (above) and to rTorrent, which ruTorrent's file manager also works through; it applies at rTorrent's next start (`systemctl restart rtorrent@<user>`). The other apps get it at install only: to add it, `systemctl edit <unit>`, add `[Service]` and `InaccessiblePaths=-/home/<user>/.ssh -/home/<user>/.gnupg` (`%i` in place of `<user>` for a unit whose name ends with `@`), then restart the app. A folder that does not exist when the app starts is not hidden.
- A file or folder name can no longer run a script in ruTorrent. The file manager and its share and media plugins put names as HTML in the page: a torrent with a folder or file named like an HTML tag ran it in the browser of the user who opened that folder, or deleted, moved, renamed, shared or downloaded that file, as that user. The media plugin also served an HTML file named like an image as a page. New installs get the fix, `box update` applies it to the plugins already there; empty the browser's cache afterwards, then reload ruTorrent.
- A user can no longer hold up the server's `box` commands with the two they run through sudo. `sudo box chpasswd <user>` took box's lock before asking the password: left at its question, or suspended, it kept every install, update and removal waiting. The password is now asked first; run through sudo by a user, `box chpasswd` and `box fix-downloads` cannot be suspended, stop after 15 minutes, and run one at a time for each user.
- Nextcloud's files can no longer be downloaded as plain files, its passwords with them, when its nginx config is missing or not loaded: the default site refuses `/nextcloud`, as it does Organizr's data, and the install stops before it copies the files when nginx did not take the config, or when `/srv/nextcloud` is already there. Existing servers: `box upgrade nginx`.
- `box install` of autobrr, qui or Netronome, run again after an install that stopped before it made the account, makes it, or does not start the app: it started with no account, and the first visitor became its admin.
- Messages of `box` no longer pass control characters to root's terminal: a user could hide or fake a message during `box deluser` with a specially named link.
- Another account of the server can no longer take over an app while it is being installed. Several apps start without a login, for a few seconds to a few minutes, until the install sets it: another account could read the API key of Sonarr, Radarr, Lidarr, Prowlarr or Medusa, which stayed valid, or become the admin of Komga, Kavita, Navidrome, Ombi, Jellyfin, Emby, Listenarr or Organizr first, and the install announced a success. A firewall rule now keeps the other accounts off the app's port until its login is set (SickChill, SickGear, NZBHydra and calibre-web too), and an admin that swizzin did not make fails the install. The master's password only goes to the app's port once the app itself listens there. Apps already installed: if other people have an account on the server, check the users listed in these apps, and renew the API key of the first five (Settings > General). `box update` closes a Komga or Kavita that never got an account to the other accounts of the server, and `box upgrade komga` or `kavita` no longer opens one whose account swizzin did not make: it says how to accept it.
- A user can no longer type commands in root's terminal while a `box` command runs (Debian 12), nor read what root types there (Debian 13). `box` starts small programs under the user's account in that terminal, and Debian lets a user take over any program of their account. `box update` sets `kernel.yama.ptrace_scope` to 1, Ubuntu's default (`/etc/sysctl.d/60-swizzin-ptrace.conf`); swizdash already did, for its own needs, and its file is replaced. To debug a program that already runs (`gdb -p`, `strace -p`), use root.
- The limit on login tries of Emby, Jellyfin and Requestrr could be avoided by writing the address another way: a slash at its end, or for Jellyfin `/emby` in the middle or its older login address. Every known form is limited now, their password reset too, and `box test` checks it. Existing servers: `box upgrade nginx`; until then `box test emby`, `jellyfin` and `requestrr` fail.
- When nginx refused the config of an app being installed (a location of the same name already in your site, for example), the install announced a success, and the app could stay open to the network without the site password. The app now goes to 127.0.0.1 before its nginx config is written, and the install stops with an error. To check an existing server: `ss -ltnp` shows 127.0.0.1 for the ports of the apps behind nginx, 10000 for Webmin and 4200 for Shell In A Box included. If not, fix the nginx error, then `box upgrade nginx`.
- The password of a ruTorrent share link can no longer be tried without limit: nginx refuses an address after 10 tries, then lets one through every 6 seconds. Downloads are not slowed down. `box update` applies it.
- acme.sh, which root runs to renew the certificates, now gets its security fixes: `box update` brings it to the version swizzin pins, where a server kept for good the one of its first `box install letsencrypt`. A newer one you installed yourself stays.
- The passwords of Komga, Gotify, Ombi, jfa-go, Seerr, calibre-web's OPDS, Uptime Kuma's `/metrics` and FileBrowser Quantum's shares can no longer be tried without limit from the Internet. Most of these accounts have the master's password, which also opens SSH. Gotify, Ombi, jfa-go, Seerr and Uptime Kuma: 10 tries, then one every 6 seconds. Komga, calibre-web and the shares: 20 wrong passwords in 10 minutes ban the address from the web ports for 1 hour, never from SSH. A phone app or an OPDS reader that kept an old password can get your own address banned: correct it, then `fail2ban-client set swizzin-refused unbanip <address>`. Existing servers: `box update` for the ban, `box upgrade nginx` for the limits.
- WireGuard: a user can no longer reach the device of another one through the VPN. Each device is at an address anyone can work out, and its shared files or remote desktop were open to every user of the VPN and every account of the server. Existing servers: `box remove wireguard` (answer no: the keys stay), then `box install wireguard`; the users keep their config file. A second device you added by hand to a tunnel must be added again, and a port of the server you forward to a device needs its own rule again, placed before the new ones.
- WireGuard no longer lets IPv6 leave beside the VPN: on a network that has IPv6, a site saw the user's real address. The server carries IPv4 only, so IPv6 is now stopped in the tunnel, and sites are reached in IPv4. Existing users: after `box remove wireguard` (answer no) and `box install wireguard`, import `~/.wireguard/<user>.conf` again, or edit the one on the device: add `, fd53:7769:7a7a::2/128` to `Address` and `, ::/0` to `AllowedIPs`. On a device where IPv6 is turned off, leave both out: the VPN may not start with them.
- Plex's settings are read and written as its own account, no longer as root: someone who got into Plex could have had root write over a file of the system, through a link planted in its folder, during `box install plex`. Nothing to do on existing servers.
- The limits on login tries now hold over IPv6: one connection has more addresses than it can use, and each of them counted as another visitor. Emby, Jellyfin, Requestrr, Gotify, Ombi, jfa-go, Seerr, Uptime Kuma, FileBrowser Quantum's second factor, ruTorrent's share links and swizdash count all the addresses of a connection (its /64) as one. All but swizdash also have a second limit, six times wider, on the network above it (its /48), for whoever holds many of them. The logins of Tautulli, Dispatcharr and Superstation, which count by address themselves, get both. Existing servers: `box update` applies the first one, except on swizdash and these three; `box upgrade nginx` applies the rest. Until then `box test tautulli`, `dispatcharr` and `superstation` fail.
- The bans for wrong passwords now hold over IPv6 too: they counted each address apart, and one connection has more addresses than it can use. SSH, FTP, the site password, Komga, calibre-web's OPDS and FileBrowser Quantum's shares count and ban all the addresses of a connection (its /64) together, as many tries and as long as for one address, each on its own ports: a ban from the web leaves SSH open. `box update` applies it. Each fail2ban jail has a second one for this (`sshd-net6`, `vsftpd-net6`, `nginx-http-auth-net6`, `swizzin-refused-net6`), which follows its settings, those of your `.local` files included. At home, the devices on the server's own network share its /64: one that keeps an old password bans them all, not the server itself. `fail2ban-client unban --all` lifts every ban. An address in `ignoreip` is not counted, but a ban of its /64 covers it: put the /64 there. The -net6 jails read `/var/log/fail2ban.log`: `box update` warns when fail2ban logs elsewhere. A server whose vsftpd was installed before v4.1.0 also gets the ban for wrong FTP passwords it never had, over IPv4 too.
- Another user of the server can no longer reach the local ports of Dispatcharr and Superstation, where they could try passwords without limit by making up an address for each try. `box update` applies it. A script or a player of theirs that used these ports goes through nginx.
- Ten wrong passwords on Tautulli from the Internet no longer lock everyone out of it. It took every visitor for the same one: behind nginx, it now counts the tries of each address. Existing servers: `box upgrade nginx`, which restarts Tautulli once. Behind a proxy that hides the visitors' addresses (Cloudflare's), they still count as one.
- Installing Dispatcharr no longer starts the server's own Redis for a few minutes, without a password, where every local account reached it.
- A Plex not claimed yet (not linked to a plex.tv account) is reached by the master only, from this server: another account, or a machine on the same private network, could link it to their own plex.tv account and see the folders you opened to it. `box install plex` asks for the claim token once Plex is ready, as it is valid 4 minutes only, `box test plex` fails until Plex is claimed, and `box update` opens it to your devices once it is. Existing servers: `box update` closes an unclaimed Plex and says how to claim it. If you use it at home without an account, your devices stop reaching it until you claim it.
- Nextcloud, Organizr and LibreSpeed each run as an account of their own (`swizzin-nextcloud`, `swizzin-organizr`, `swizzin-librespeed`), no longer as nginx's: a flaw in one of them opened the files of the others, the downloads nginx serves, and Netdata and Maintainerr, which let nginx in without a login. Organizr's database and Nextcloud's files are closed to nginx too. Existing servers: `box upgrade nginx` moves Organizr and LibreSpeed. A Nextcloud already installed stays as it is, and so does the account of its `occ` command (`www-data`); on a new one it is `sudo -u swizzin-nextcloud php /srv/nextcloud/occ`.
- Another user of the server can no longer try the master's password without limit on the local ports of Gotify, Ombi, Komga, calibre-web, FileBrowser Quantum, Uptime Kuma, Netronome, shinkro, Requestrr, Emby, Jellyfin, Bazarr, Mylar, Medusa, SickChill, SickGear, Sportarr, Listenarr, the Calibre content server, Syncthing, Resilio Sync, The Lounge, Notifiarr and Tautulli, where the limits of nginx do not apply. `box update` applies it. A script or an app another user runs that calls one of them on `127.0.0.1` (a Gotify notification) must use its web address instead, `https://<server>/gotify/`, with its API key. Mylar, Medusa, SickChill, SickGear, the Calibre content server, Syncthing, Resilio Sync, The Lounge, Notifiarr, Netronome and shinkro ask for the master's site password there, which is not to be shared. The master's apps and the other services of the server (Plex or Tautulli, which call shinkro) are not concerned.
- A user can no longer have nginx connect to another app or another user's port by writing it as the port of their own autobrr, qui, qBittorrent, Deluge or Transmission: nginx may connect to the ports closed to their account. Such an instance has no web address until its port is its own, and `box upgrade nginx` says so.
- The local ports of Webmin and Shell In A Box stay protected while they are stopped: an account that took the port then could show a false login page behind your site. `box update` applies it.
- ruTorrent's ratiocolor plugin is installed at a version that was checked, no longer the latest one of the day: a change of its author's account would have run a script in every user's browser. The installs until today have that same version. A plugin whose download is cut is no longer left half installed.
- Thirty services more run in a systemd sandbox, the first ones being the torrent clients, the *arr apps, SABnzbd, Komga and The Lounge: a `/tmp` of their own, the system and the kernel's settings read-only. Those that write media, downloads or a library keep writing where you tell them. jfa-go, Kavita, The Lounge, Netronome, Ombi, shinkro, Tautulli and ZNC write nowhere but in their own folder. A script such an app runs no longer shares files with the rest of the server through `/tmp`: use another folder. rTorrent stays as it was, ruTorrent reads in `/tmp` what rTorrent's commands leave there. Existing servers keep their services as they are: `box remove <app>` (keep its settings), then `box install <app>`, gives them the sandbox.
- `box remove nginx` no longer opens Listenarr, Requestrr, SABnzbd, Sportarr, Transmission, Uptime Kuma or FileBrowser Quantum to the network when their own login was turned off: anyone could have used them. They stay on `127.0.0.1`, and a message says what to do.
- A user can no longer hold up a `box update` for good, and every other `box` command with it: a special file in place of one of their settings, or a process of theirs they stop, made it wait without end. What `box update` runs as a user now ends after 60 seconds (1 hour for the access rights of a whole download folder).

### Changed
- The rules that keep other local accounts off the apps' ports are worked out about 4 times faster, and are the same: `box install`, `box remove`, `box adduser`, `box deluser`, `box update` and `box upgrade nginx` spend that much less time on them. The list of listening programs is read once instead of once per port, and systemd no longer reads all its units again each time. They are also worked out fewer times: once for all the users when autobrr or qui is installed, once in `box deluser`, and no longer before Emby's first start when no rule covers its port.
- qBittorrent 5.3.2 (from 5.3.1): its web interface no longer cuts a connection in the middle of a request, and files keep their right path once a folder is renamed. `QBITTORRENT_VERSION=5.3.1` is now refused. Servers on 5.3.1: `box update`, then `QBITTORRENT_VERSION=latest box upgrade qbittorrent`.
- **`box update` no longer repairs what swizzin wrote before `17b7ff85` (2026-12-27, 15:47 CET)**: the older units, sudo rules, web logins and nginx or ruTorrent settings, nor does it move ruTorrent to the account of each user, even where another line of this list, above or below, says that `box update` applies it. A server whose last `box update` was before, or that still has `/install/.rutorrent.account`: as root, `git -C /etc/swizzin fetch && git -C /etc/swizzin checkout 7b082bf5 && box update --dev`, the last command again until it reports no problem, then `git -C /etc/swizzin checkout 17b7ff85 && box update --dev`, the same way, then `box update`.
- `box remove nginx` keeps a copy of `/etc/nginx` and `/etc/php` in `/root/nginx-saved-<date>-<random>`, and removes nothing when it cannot make it: the sites, certificates and PHP settings you had added were deleted without a word.
- `box remove webmin` and `box remove netdata` ask before deleting their settings and history, as the other apps do. The default is no, and a new install uses them again. `WEBMIN_PURGE` and `NETDATA_PURGE` answer without a question.
- `box upgrade deluge` and `box upgrade qbittorrent` no longer ask whether to compile libtorrent again when the right version is already built, and no longer do it without a terminal. `LIBTORRENT_REBUILD=yes` compiles it.
- New installs of Nextcloud have a cache in memory (Redis), which only Nextcloud's own account can reach.
- New installs of The Lounge keep the last 10,000 messages of each channel in memory, its default, no longer all of them until its next restart. The logs on disk stay whole. Existing servers: delete the line `maxHistory: -1,` of `/opt/lounge/.thelounge/config.js`, then `systemctl restart lounge`.
- The install of Sonarr, Radarr, Lidarr, Prowlarr, Medusa, SickChill, SickGear and NZBHydra starts the app twice, no longer three to five times, and SickGear's no longer waits a fixed 15 seconds.
- The firewall rules `box` writes at the end of each install, removal and update take a few seconds less with many apps, and so does `box status`: they no longer have systemd list every unit of the server, nor go through its processes again for each app. `box upgrade nginx` starts two Pythons for each *arr app, not eight to ten.
- nginx keeps Dispatcharr's channel logos and film pictures for 24 hours, and its guide's posters for 14 days, in `/var/cache/swizzin-dispatcharr` (512 MB at most), as Dispatcharr's own image does: each visit fetched all of them again from the provider, through the one process that also carries the live streams. A logo you change may take a day to reach the players: after `rm -rf /var/cache/swizzin-dispatcharr/*`, nginx fetches it again. Existing servers: `box upgrade nginx`.
- With quotas, ruTorrent's disk indicator starts three programs at each refresh, no longer a dozen, and shows the disk to a user without a limit: it showed them a full disk. Existing servers: `box upgrade rutorrent`.
- `box` prints and logs its messages, and completes its commands, without starting a dozen programs each time.
- `box install` and `box remove` call apt once for all the packages of an app, not once for each. When another apt still holds its lock after 10 minutes, they stop and name it.
- `box upgrade <app>` no longer runs every update script again when swizzin has not changed since they last succeeded. `box update` always does.
- `box status` asks systemd and apt once for all the apps, and `box update` asks fail2ban its questions once.
- `box install letsencrypt` for a domain other than the main site's no longer stops nginx, nor do its renewals. Existing certificates: run it again for that domain.
- `box update` writes ruTorrent's nginx config again, whole. It keeps your `allow`, `deny`, `satisfy` and `include` lines and another password file. Anything else you had changed, **an access rule written another way (`if`, `auth_request`) included**, is only in `/etc/nginx/apps/rutorrent.conf.bak`: add it again.
- `box upgrade rtorrent` builds the new version before it touches the installed one, and installs eight fewer packages.
- Jellyfin's video is no longer encrypted twice inside the server: nginx reaches it over plain HTTP on 127.0.0.1. Existing servers: `box upgrade nginx`.
- New installs of Nextcloud run its background jobs every 5 minutes, not when someone opens a page.
- nginx no longer installs php-dev, which nothing used. To remove it from an existing server: `apt purge php-dev`, then `apt autoremove`.
- Upgrading qBittorrent or Deluge restarts each client once, not twice. On new installs, a Deluge that fails is retried every 10 seconds, instead of staying stopped after five quick tries.
- A reinstall of Mylar over kept data keeps a login of another name than the master's.
- Building Deluge, qBittorrent or rTorrent on the server compiles one file per 1.5 GB of available memory, and no more than one per core: one per core could fill the memory of a server with many cores, and the kernel then killed another user's app. It warns first when memory or disk is short, and no longer builds in `/tmp` where that is in memory (Debian 13). A server short of memory builds more slowly.
- Organizr's install no longer makes a fail2ban jail: it read a file Organizr no longer writes, so it never banned anyone. Only who gives the master's site password reaches Organizr, and wrong ones are banned there.
- `box adduser` waits 15 seconds at its end, to check that the user's apps stay up.
- New installs of FileBrowser Quantum leave `~/.cache` out of the index and the search; the folder can still be browsed. They also no longer show `~/.ssh` and `~/.gnupg`, which it cannot open. Existing servers: in `~/.config/filebrowserquantum/config.yaml`, add these lines under `name: Home`, `config:` lined up with `name:`, then `systemctl restart filebrowserquantum`:
  ```yaml
        config:
          rules:
            - folderPath: /.cache
              viewable: true
            - folderPath: /.ssh
            - folderPath: /.gnupg
  ```
- swizdash 0.1.37 (`box update`, then `box upgrade swizdash`), from a third audit of the dashboard's code: it starts with a damaged usage history; the window that follows an install or a removal stays and says how it ended; Restart and Shut down are refused while box installs, removes or upgrades an app; long service logs can be read, and no other account can glimpse them; a service that fails shows systemd's reason; the home page warns about reallocated sectors, for as long as the disk has any, and uncorrected memory errors; reading SMART no longer wakes a sleeping disk; Copy diagnostics leaves the server's name out of the disks' names.
- The club-QuickBox theme of ruTorrent no longer has each user's browser ask GitHub once a day for a newer version, nor shows that notice: `box update` keeps the theme up to date. Reload ruTorrent after `box update`.
- `box remove rtorrent` keeps each user's `~/.rtorrent.rc` (folders, limits, scripts) as `~/.rtorrent.rc.bak`, or `.bak-<date>` when there is one already, and says so: it deleted it without a word. A new install still writes its own; copy back the lines you want.
- Transmission's web interface gets a free port from 9118 to 9490, no longer the one after the highest in use. Existing users keep theirs.
- `box upgrade mylar` keeps the last copy of `config.ini` and `mylar.db` next to them (`.bak`). Delete the older `~/.config/mylar/swizzin-backup-*` folders: they hold the password.
- On a server with one core, rTorrent is now compiled with the same optimizations as with two (`-O2`, no longer `-O1`): the build takes longer, and a little more memory when less than 512 MB is free. `box upgrade rtorrent` applies it.
- `box install rtorrent` and `box test rutorrent` no longer read every user's files once for each user, which counted on a server with many.

### Fixed
- An app whose `box install` failed twice in a row no longer starts at the next boot: its service stayed enabled, without the firewall rule that keeps other local accounts off its port. The next successful install enables it again.
- SABnzbd behind nginx refused every visitor from the Internet ("External internet access denied"), after the site password: it let in only the server's own network. They now reach its login page, and its API still asks for its key. Existing servers: `box upgrade nginx`; until then `box test sabnzbd` fails. Without nginx it still refuses them, and `box remove nginx` sets it back: before SABnzbd 5.2, nothing limits the tries on its password there. swizzin only changes "No access", its default, and "Full Web interface": to keep its web page to your own network behind nginx too, set "External internet access" in its settings to "Add NZB files" or one of the two API choices.
- `box upgrade flood` is no longer undone for everyone when the Flood of one user no longer starts (their quota is full, their settings are damaged): it upgrades the others, names that user and ends with an error. It goes back to the previous release only when no Flood answers.
- `box install letsencrypt` no longer gives Cloudflare the private address of a server behind a NAT (a home router, some hosts): the certificate was issued, all looked fine, and the domain led nowhere. It asks for the public address, or takes it from `LE_IP`; without either, it stops before it creates the record, as an unattended `setup.sh` does. A record made before keeps its address: change it in Cloudflare.
- `box remove nginx` says that browsers which opened the site with its Let's Encrypt certificate only use HTTPS for that name for 6 months: the `http://` addresses it gives do not open there with the name. The server's IP address does.
- Emby can be installed on a server whose Jellyfin is behind nginx: the firewall kept the port they share for Jellyfin, disabled for it, and the install stopped after 5 minutes. The port now goes to the one that runs, or is being installed.
- A full disk or a power cut while `box` writes a password file (`/root/.master.info`, `/root/.swizzin/users/<user>.info`) no longer empties it: the `box` commands that need the master failed from then on.
- Sonarr, Radarr, Lidarr, Prowlarr, Bazarr, Medusa, SickChill, SickGear, NZBHydra and NZBGet, installed again without nginx over the settings they had behind it, are open on their own port again: they stayed on 127.0.0.1, and the install gave an address that did not answer. One you put on 127.0.0.1 yourself is opened too, always with its login. `box remove nginx` no longer changes the address you gave Bazarr, Medusa, SickChill or SickGear yourself.
- Seerr no longer stays behind the site password when nginx refuses its new config once at the end of its setup: it tries again every minute.
- `box remove nginx` goes on when apt refuses to remove PHP: it stopped there, nginx already gone, the apps closed to the network and swizzin sure that nginx was still installed. PHP then stays, and a message gives the command to remove it.
- Nextcloud can be installed again after `box remove nextcloud`, then `box remove nginx`: PHP no longer loaded its images module (`gd`), and the install stopped. A server already in that state: `ucf --purge /etc/php/<version>/mods-available/gd.ini`, then `apt install --reinstall php<version>-gd`.
- **Nextcloud updates itself again from its administration page (Administration settings > Overview).** Its code belonged to root, and that page refused to start: its security updates never came. Existing servers: `box update`, then update Nextcloud there.
- `box upgrade nginx`, cut by a lost connection or a full disk, no longer loses the main site and its host name: the former site is put back.
- `box update` no longer cuts the install of calibre-web's Python packages after 60 seconds, which could stop it from starting.
- An apt install that fails no longer leaves nftables, or another service it installs, unable to start.
- **SABnzbd: `box upgrade nginx`, `box install nginx`, `box remove nginx`, or a reinstall replaced the address of all its news servers with 127.0.0.1 or 0.0.0.0, and nothing downloaded any more.** Check Config > Servers in SABnzbd: type each address again, the rest is kept. `~/.config/sabnzbd/sabnzbd.ini.<version>.bak`, left by `box upgrade sabnzbd`, may still have them.
- A download through ruTorrent no longer fills the system disk with a temporary file of up to 1 GB. ruTorrent's logs are rotated.
- `box upgrade nzbget`, `box upgrade rutorrent` and `box upgrade rclone` put the former version back when the new one does not work.
- vsftpd kept the certificate of the old domain after a change of domain: it follows it now, and `box update` replaces one that has expired. The certificate of another name you chose for FTP stays.
- A new install keeps the settings of FileBrowser Quantum and The Lounge that `box remove` said it kept.
- A new install over kept data keeps the port of Kavita, Komga, Gotify, FileBrowser Quantum, Superstation, Uptime Kuma, Dispatcharr, Listenarr, Seerr and swizdash.
- `box upgrade kavita`, cut midway, is recovered by the next run, and `box remove kavita` keeps the data a failed upgrade left aside.
- `box upgrade emby` downloads the installed version only when it has to put it back, and no longer refuses to leave a release GitHub has no checksum for.
- Navidrome's picture and share links no longer point to 127.0.0.1. Existing servers: `box upgrade nginx`.
- `box chpasswd` changes a Transmission password saved under the new names of its settings, warns when Transmission, Deluge or qBittorrent kept the old one, and no longer loses the change when it comes during an app's automatic restart.
- An install uses fresh apt lists: they could be weeks old. It also says when nginx did not reload.
- `box remove` no longer leaves rules that close a Plex installed by hand, Gotify's systemd drop-in, nor files of Komga, transfer.sh and LibreSpeed. `box uninstall` removes fpm.
- `box remove nginx`, run again after it could not move the users' ruTorrent settings, deleted them.
- An install whose repository apt cannot read (none yet for a new Debian or Ubuntu, a repository down) takes it back: it stayed, and every other `box install` or `box upgrade` that uses apt then failed. This covers Jellyfin, Plex, Netdata, jfa-go, Syncthing, Tailscale, Webmin, Resilio Sync and Node.js. A server where one was left: delete its file in `/etc/apt/sources.list.d`.
- `box install dispatcharr` over a database `box remove` kept copies it first, to `~/.config/dispatcharr/backups/dispatcharr.kept.dump`: the new version converts it for good, and nothing could bring it back when that failed. It is now put back as it was.
- `box remove dispatcharr` keeps Redis when you turned it on since for something else, and Redis or PostgreSQL when another package needs them: it deleted them with their data.
- `box install tautulli` without nginx, over settings kept from when it was there, opens it on its port: it stayed on `127.0.0.1`.
- autobrr, qui, Netronome and shinkro, installed again without nginx over settings kept from when it was there, open on their own port: they stayed on `127.0.0.1`, where nobody could reach them, while the install gave their address.
- calibre-web keeps the password of its mail server through `box remove` and `box install`: only its settings were kept, not the key that password is stored with, and calibre-web emptied it.
- `box install calibre` no longer announces a library it could not create, when the sample books could not be downloaded for example. The library is made by the master: a folder on its way (`~/media/books`) belonged to root, and they could add nothing to it.
- `box remove vsftpd` deletes its fail2ban jail again: with its log file gone, fail2ban no longer started at the next reboot, and nothing banned password guessing. If you removed vsftpd since the last update: `rm -f /etc/fail2ban/jail.d/swizzin-vsftpd.conf && systemctl restart fail2ban`.
- `box adduser` can be run again after a failure or a lost connection, with no password to give: it sets up only what is missing (an app, the disk quota, the user's sudo rule). It answered that the user already exists, and only `box deluser`, which deletes their home, got out of it. It also exits with an error and names what is missing when an app or the quota could not be set up, where it announced a success. A user whose `box adduser` failed before this update still gets "User already exists": run `bash /usr/local/bin/swizzin/install/<app>.sh <user>` for each missing app, then `systemctl enable --now <app>@<user>`.
- `box adduser` sets up autobrr and qui again: since the last update it stopped them each time, saying that they could not be set up for the master.
- `setup.sh` exits with an error when an app could not be installed or when the `--post-command` failed: a script that ran it saw a success.
- `box test` fails when no app is installed: it announced that all tests had passed.
- `box update` keeps the `conf.php` of ruTorrent's share plugin (longest duration, mandatory password...) when it installs a new version of the plugin: it went back to swizzin's settings without a word.
- Public downloads no longer stop ruTorrent for everyone. Each file sent by ruTorrent holds one of its PHP processes until it has all gone, and there were 5 for every user, API client and public share link together: one share link opened five times was enough. Each user now has 20 processes, and 10 more for their public links, which only run while needed; a public download stops when the visitor leaves. `box update` applies it.
- A ruTorrent share link deleted while someone downloaded its file no longer comes back once the download ends.
- An nginx error in another app's config no longer takes ruTorrent's protections away. During `box upgrade nginx`, ruTorrent went back to the PHP account every app shares, received the users' passwords again, and refused Sonarr, Radarr and autobrr (403) until `box upgrade rutorrent`. `box update` gives back what is missing; when it says that nginx refuses its config, fix the file it names and run it again.
- A full disk no longer leaves an app without its nginx config or its site password: swizzin checks its copy of a file before it changes it, `box install letsencrypt` included.
- `box install rutorrent`, after a `box remove` that kept the users' settings, puts the file sharing plugin back with its limits when it was installed: the install said that the old share links worked, and they answered 404. ruTorrent removed before this update: `box rtx install-plugin filemanager-share`.
- `box install rutorrent` puts the users' kept settings back even when an earlier try stopped half-way, and stops with a message when it cannot: it gave each user empty ones and said nothing, and the next `box remove` deleted the kept ones. Existing servers: when `/root/rutorrent-profiles.kept` is there while ruTorrent is installed, it holds settings that were never put back. To use them, replace the user's folder, whose present settings are lost: `rm -rf /srv/rutorrent/share/users/<user>`, `cp -r /root/rutorrent-profiles.kept/<user> /srv/rutorrent/share/users/`, then `box update`, which gives it to them. `box remove rutorrent` now moves them to `/root/rutorrent-profiles.kept.<date>` instead of deleting them.
- `box rtx install-plugin` exits with an error when filemanager-share, filemanager-media or geoip could not be installed: it reported a success.
- `box test rutorrent` fails when the ruTorrent of a user does not run as them, when the users' settings can be read from the web, or when the share links do not open. `box test rtorrent` checks that each rTorrent answers, not only that its service runs. When one fails after this update, run `box update`, then the test again.
- The web logins (`/etc/htpasswd`) are written to a new file, then renamed over the old one: `box adduser`, `chpasswd` or `deluser` interrupted while it wrote them left the file empty, and nobody could log in to the site any more.
- `box remove nginx` also deletes Organizr's fail2ban jail, whose log file goes with Organizr: fail2ban no longer started at the next reboot, and nothing banned SSH password guessing. On a server where it happened: `rm -f /etc/fail2ban/jail.d/organizr-auth.conf /etc/fail2ban/filter.d/organizr-auth.conf && systemctl restart fail2ban`.
- `box upgrade <app> <app>...` goes on after an app that fails, and names every app not upgraded at the end: it stopped at the first one without a word on the others.
- `box upgrade rutorrent` and `box upgrade librespeed` clear PHP's cache of compiled files: for up to 4 minutes, the app ran a mix of its old and new version.
- `box uninstall` names the packages swizzin installed for itself, which it keeps: the list was empty.
- After a Debian or Ubuntu release upgrade, Bazarr, calibre-web, Mylar, SABnzbd, SickChill and SickGear no longer started: the new Python does not find the packages they were installed with. `box update` repairs them and says which ones work again. When it cannot repair one, it names it, exits with an error and gives the command to run; its settings are kept. `box upgrade sabnzbd` and `box upgrade mylar` work in that state too.
- A `box update` cut short by a power cut or a lack of memory no longer blocks the next ones: it deletes the lock files git left behind. Blocked now? Run `rm -f /etc/swizzin/.git/index.lock` once, then `box update`.
- `box install` no longer announces a success for an app that did not start: it ends with an error, and can be run again once the cause is fixed. This covers every app with a service, among them autobrr, qui, Netronome, shinkro, ZNC, Quassel, Requestrr, NZBHydra, Uptime Kuma, Superstation, transfer.sh, Plex, Emby, Jellyfin, Navidrome, Ombi, vsftpd, rTorrent, Tailscale, Flood, Seerr, Webmin and Shell In A Box; Decluttarr, which does not run before its connection to the *arr apps works, keeps its warning. In the per-user apps, the master's instance not starting fails the install, another user's gives a warning.
- `box install` of autobrr, qui, Netronome, shinkro, Flood, NZBGet or ZNC over kept settings checks that their port is still free. When it is not, a new port is written in the settings and shown: update the programs that connect to it directly, such as an IRC client for ZNC. Medusa, SickChill and SickGear go back to port 8081, the one nginx expects.
- `box install` of the Python apps no longer adds the system's `python3-pip`, and SickGear and Bazarr no longer get packages they do not use. Those already installed stay.
- Jellyfin: new installs write the network settings under the names Jellyfin reads. Nothing to do on an existing server.
- `box upgrade` of autobrr, qui, Netronome, shinkro, Deluge, qBittorrent, rTorrent, ruTorrent, NZBGet, Plex and Emby checks that the app stays up, or answers, before it says it succeeded: a release that crashed at its start passed for a good one, and the command, run again, said it was up to date. autobrr, qui, Netronome and shinkro go back to their last release and databases when no instance stays up.
- An upgrade cut by a lost SSH session or a Ctrl-C no longer leaves the app stopped: the swap of versions goes on to its end. After a power cut, the next `box upgrade <app>` starts the app again; it left it stopped and deleted the previous version unchecked.
- `box install` of an app `box remove` kept the settings of uses them again: Navidrome, Jellyfin, Gotify, Kavita, Komga, Uptime Kuma, SABnzbd, Mylar, Jackett and Sportarr got a new config file, and the music folder, the Usenet servers or the API key were lost. Only the settings swizzin imposes (port, address, base URL, login) are written again.
- `box install`, run again after an install that failed once the app was started, stops that app first: the new install waited for it on another port, and failed each time (qBittorrent, Deluge, Transmission, Seerr, Listenarr, Notifiarr, Komga, Kavita...).
- A failed install of calibre-web keeps the users, shelves and settings `box remove` kept, and can be run again: its message had you delete the only copy.
- `box remove rutorrent` stops, nothing removed, when the users' settings it must keep cannot be moved (a full disk): it deleted them. `box remove nginx` then leaves them in `/srv/rutorrent`, readable by root only until ruTorrent is installed again.
- `box remove nginx` stops nginx only once apt agreed to remove it: a refusal left every site down.
- `box remove nginx` says that an app is open on its own port only when its config was written. It could announce an address where nothing answered.
- `box update` no longer points your own PHP sites at the PHP every app shares. A site with a PHP pool of its own ran as `www-data` after each update. If it happened to you, put your socket back in the site's `fastcgi_pass` line, then `systemctl reload nginx`.
- `box update` lets PHP take requests of 100 MB, above its limit of 92 MB for one file, where 64 MB applied to both. nginx's own limit still comes first: 40 MB on the main site, 512 MB for Nextcloud.
- `box install` says how to give up an app whose install failed after its service was made: `box remove` refused it.
- `box test duckdns` fails when the last answer of DuckDNS is over 15 minutes old: it passed for as long as the last answer received was good, even with cron stopped for weeks.
- `box install duckdns` suggests Let's Encrypt when nginx is installed, which it needs; it did so only without nginx.
- `box remove nginx` puts Organizr's files in a new folder each time (`/root/organizr-saved-<date>-<random>`), and says when they could not be moved: with a copy from an earlier removal there, it left them in `/srv` and announced that they were saved.
- Building qBittorrent or Deluge works when `archives.boost.io` is down: the second address for Boost, SourceForge, was always refused.
- Transmission's install no longer fails when another program has port 9091, and a user can no longer give the next one a port that does not exist.
- The Ping monitors of Uptime Kuma work on Debian 12. Installed before this update: `box test uptimekuma` gives the command to run.
- `box install calibre` works on Debian 12, with the older version of the distribution: it stopped after a long download, as calibre's own release no longer runs there.
- `box upgrade calibre` does nothing when calibre is up to date: it downloaded and installed it again each time.
- `box upgrade mylar` goes back to the old version when the new one only answers errors, and no longer goes on when its Python packages could not be installed.
- Mylar starts again after a crash. Installed before this update: `sed -i 's/^Restart=.*/Restart=always\nRestartSec=10/' /etc/systemd/system/mylar.service && systemctl daemon-reload`.
- `box install bazarr`, after a removal that kept its data, no longer loses track of them when it fails half-way.
- `box remove jfago` works when an apt repository of the server is broken, and can be run again.
- `box test decluttarr` fails when Decluttarr stops and starts again without working: it passed three times out of four.
- Seerr's timer waits for a running `box` command before it changes nginx's config.
- Prowlarr behind nginx: a Sonarr or Radarr on another machine can download what it finds, no longer only search. Existing servers: `box upgrade nginx`.
- `box upgrade rtorrent` starts again on the new version an rTorrent that was started while it compiled: it stayed on the old one until its next restart.

## [4.1.0] (Dec 24 2026)

### Added
- `box test letsencrypt` checks the certificates `box install letsencrypt` put in `/etc/nginx/ssl`: each is there, valid at least 21 more days (acme.sh renews it well before) and renewed by acme.sh, acme.sh's cron job exists, and port 443 serves the certificate the main site's nginx config names, which fails when a renewal was not followed by an nginx reload. Without a certificate it warns that there is nothing to check. It ran the generic test, which always failed: Let's Encrypt has no service, port or page. It still runs only when named, having no lock.
- `box test` of calibre-web, Ombi, SABnzbd, Tautulli and Webmin, which ran the generic test: each checks its service (enabled and active), its port, its page through nginx, and that its own login refuses a request without it on its port (calibre-web, Ombi and Tautulli have no site password in front; Webmin shows its login form). The generic test passed with calibre-web's anonymous browsing on, or Tautulli's or Ombi's login off.
- `box logs <app> [<user>] [-f] [-n <lines>]` shows an app's journal without knowing its service name: the units of per-user apps (`qbittorrent@<user>`, every user's or the one given), of apps whose unit has another name (`emby-server`, `plexmediaserver`, `wg-quick@wg<uid>`) and of apps with two (Deluge, Dispatcharr). With swizdash, it also names the app's own log file. Bash completion offers the installed apps (#379).
- `box status` shows on one screen whether the server is fine: swizzin's commit against `origin/master`, the OS, uptime, reboot required; per installed app its service state (per-user apps as `2/3 up`), restarts, active since, web address, version and last `box test`; disk, memory and failed services; then the problems. It exits `0` without a problem, `1` with one, `2` when it cannot read the state. Versions come from swizdash's catalog when swizdash is installed: apt's lists, or the latest GitHub release kept 6 hours in swizdb, checked again by `box status --refresh`, the only option that uses the network. `box test` now keeps each app's last result in swizdb (`box-test/<app>`) for it (#380).
- `box install letsencrypt` with Cloudflare accepts an API token limited to the zone (Zone:Read and DNS:Edit), which it asks for first, where it only took the global API key, which can change anything on the account. Unattended: `LE_CF_TOKEN`, with the optional `LE_CF_ZONE_ID` and `LE_CF_ACCOUNT_ID` (needed for a token the account owns rather than a user); `LE_CF_API` and `LE_CF_EMAIL` still give the global key. acme.sh keeps what it was given for the renewals: after switching between a token and the global key, delete the `SAVED_CF_*` lines in `/root/.acme.sh/account.conf`, then run `box install letsencrypt` again.

### Security
- Bazarr's data folder is the master's only: its database, which holds the notification addresses with their tokens (Discord, Telegram, email), was readable by every account of the server. Existing server: `runuser -u <master> -- chmod 700 /opt/bazarr/data` (#434).
- The installs of Medusa, SickChill and SickGear make `/opt/<app>` its owner's only before the app's first start, where every account of the server could read its first `config.ini` until swizzin set the login. Existing servers: nothing to do (#434).
- swizdash's service, and the root helper it runs through sudo, now run with `ProtectSystem=strict`: they write only to the job files in `/var/log/swizdash`, to `/run` and to the dashboard's own `/var/lib/swizdash`, where `ProtectSystem=full` left `/var`, `/opt` and `/srv` writable. This limits what a bug in the helper could overwrite; the helper still starts installs, removals and the backups before removals in their own unit, outside this sandbox. The unit also gets `ProtectKernelLogs`, `ProtectClock`, `ProtectHostname`, `RestrictNamespaces`, `RestrictSUIDSGID` and `SystemCallFilter=@system-service` (with `quotactl`, for the quota shown on the dashboard; a call outside it fails instead of stopping the dashboard, which Node may make on Debian 12 or on a recent CPU), and creates `/var/log/swizdash` at each start, which a `/var/log` emptied at boot (log2ram) would otherwise lack. Existing servers: `box update` writes the unit again and restarts swizdash, and puts the previous unit back when swizdash no longer answers with it (it tries again at the next `box update`). `box remove swizdash` that keeps the usage history (the charts) now keeps the `swizdash` account too: deleting it gave its uid, and the history with it, to the next system account an install created. `box install swizdash` gives a history kept by an earlier removal, whoever owns it now, back to the new account (#425).
- What root builds or installs for rTorrent, qBittorrent and Deluge is now checked before use, where it was taken from GitHub unchecked: the source archives of rTorrent and its libtorrent, and of qBittorrent, against a sha256 per version; libtorrent-rasterbar and Deluge against the commit of their pinned tag, so a moved tag is refused; the qt6-swizzin and zlib-ng packages installed with `dpkg` where the distribution's Qt is too old (Debian 12, Ubuntu 24.04), against a sha256 per distribution and arch; and each user's ltConfig Deluge plugin, against its sha256. The versions built are now pinned: qBittorrent 5.1.4, 5.2.4 and 5.3.1 (`latest` is 5.3.1; another `QBITTORRENT_VERSION` is refused), libtorrent-rasterbar 1.2.20 and 2.0.16, Deluge 2.2.0, where the latest release on GitHub was taken at each build; a new release comes with a swizzin update (CONTRIBUTING, "Updating pinned build sources") (#416).
- `box install letsencrypt` installs acme.sh from its GitHub release archive, pinned to a version and checked against its sha256, where it ran the script `get.acme.sh` served as root without checking it, which installed acme.sh's development branch; when acme.sh cannot set Let's Encrypt as its certificate authority, it installs that version again where it ran `acme.sh --upgrade`, which also downloads and runs unchecked code. A server keeps the acme.sh it has (see CONTRIBUTING to move the pin); an `AUTO_UPGRADE='1'` line in `/root/.acme.sh/account.conf`, which swizzin never writes, still lets acme.sh upgrade itself unchecked: delete it to stop that.
- `box install calibre` and `box upgrade calibre` install calibre from the archive of its latest GitHub release, checked against the sha256 GitHub gives for it, where they ran calibre's installer script as root without checking it (the installer then checked the archive). The new calibre replaces the installed one only once its `calibredb` runs on the server, and the installed one is put back when its post-install step fails: calibre 9.20 and later need glibc 2.38, which Debian 12 does not have, and the installer refused it there too.
- `box install netdata` installs Netdata from its signed apt repository (`repository.netdata.cloud`, stable channel), where it downloaded Netdata's install script and ran it as root without checking it: a changed script ran as root on the server. apt now checks every Netdata package against Netdata's key, and Netdata updates with the system's packages (`apt upgrade`). The package's service is masked during apt, and starts only once its socket setting is written. `box remove netdata` purges every Netdata package, its apt source and key, an install by the old script included. If `apt upgrade` asks about `/etc/netdata/netdata.conf`, keep your version: it holds the socket setting, without which Netdata listens on port 19999 of every address (`box test netdata` checks it). Existing server: the old script turned on Netdata's own daily updater, which downloads its newest updater script and runs it as root without checking it; turn it off with `systemctl disable --now netdata-updater.timer` (Netdata then updates with `apt upgrade`, from the same signed repository), or run `box remove netdata`, then `box install netdata`, which drops Netdata's history.
- Behind nginx, other machines can no longer reach Emby on its own port, 8096: a firewall rule refuses every connection to it that does not come from this server. Emby listens on every address, has no setting to listen on 127.0.0.1 only (its `LocalNetworkAddresses` setting changes nothing), and answers in plain HTTP there, so a login sent to it crossed the network unencrypted; the only guard was an Emby setting, sent through its API, which an Emby stopped at install time, or a master password changed since, left unset with a warning. The rule is in the table swizzin already writes (`inet swizzin_local`, `/var/lib/swizzin/local-guard.nft`, loaded at boot by `swizzin-local-guard.service`), follows the port the nginx config of Emby hands requests to, and changes nothing for nginx or for the Emby apps that connect through `/emby/`. Emby's own setting stays, as a second guard. Its discovery and DLNA ports (UDP 7359 and 1900) stay open but point to port 8096, which Emby's own setting already refused to other machines: Emby apps set to `http://<server>:8096` must use `https://<your server>/emby/`, and DLNA players on the network cannot play from it. `box remove nginx` takes the rule away with Emby's nginx config, `box install nginx` and `box upgrade nginx` write it again, and `box test emby` fails without it. Existing server: `box update`.
- Only its owner, nginx and root can now connect to the port of each user's qBittorrent, Transmission, Deluge (web interface and daemon), Flood, qui and autobrr on this server, and only its owner can answer on it: an nftables rule per port, in a table of swizzin's own (`inet swizzin_local`), which leaves the other rules (fail2ban, Docker, the admin's) alone. Any local account could connect to these ports on 127.0.0.1 and try a user's password there (for the master, also SSH and sudo), make the account of a Flood before its install did and drive that user's rTorrent, or take the port while the app restarted and receive the logins nginx passed on. Seerr and jfa-go get the same rule, the master allowed too (an SSH tunnel to their setup page comes from the master's account), and jfa-go's account on Seerr's port: until their setup is done, their page made whoever reached it first their admin. The rule refuses a connection's first packet from another account and drops an answer to it from another account than the app's, a syncookie answer included. A port a user's settings name is left out, with a warning naming it, when it is below 1024, another user's, another swizzin app's, or one another account listens on: a user cannot make Sonarr's port, or another user's, theirs. The rule stays once they are set up. The rules are in `/var/lib/swizzin/local-guard.nft`, loaded at boot by `swizzin-local-guard.service` before the network and the apps start, and written again when one of these apps is installed or removed, at `box adduser` and `box deluser`, and at every `box update`, which also writes them for servers that already have these apps and follows a port changed in an app's own settings. swizzin installs the `nftables` package when `nft` is missing, only on a server with a port to guard (see the next entry); a server with none gets nothing. What changes: an app of one account can no longer reach another account's client on 127.0.0.1 (a Sonarr of the master sending to another user's qBittorrent), which swizzin never set up; the master's apps still reach the master's own clients, each user's autobrr, qui and Flood their own. An admin who starts, restarts, reloads or stops `nftables.service`, whose `/etc/nftables.conf` and stop flush every table, gets the rules back at once (a drop-in, `/etc/systemd/system/nftables.service.d/swizzin-local-guard.conf`, loads them after each). A user who names another user's port in their app's settings cannot take it over: the port the per-user nginx upstream (or, without one, the running app) gives a user stays theirs. A server whose kernel has no nftables (some containers) gets a warning at each `box update`, which no longer fails for it. `box test` checks for each of these apps that another local account is refused, and asks its "no login" question as `www-data` instead of `nobody` there.
- Every local port nginx hands requests to now answers only from the app's own account (and root): another local account that took the port while the app restarted received what nginx passed on, the site password nginx forwards to some apps (the master's, which is also SSH and sudo) or what a user types in an app's own login form. The rule lets anyone connect, as before, and only stops another account from answering. The ports are read from the nginx confs (`proxy_pass` and upstream servers on 127.0.0.1, `localhost` or `[::1]`, from 1024 up; a socket backend needs none), so an app added later is covered too. The account is the one the running app's service listens as, or, while it is stopped, the `User=` of its unit; a port whose account cannot be told, or that another account's own `<app>@<user>` instance holds, gets no rule. On a server with an app behind nginx on a local TCP port, `nftables` is now installed (masked, so its own unit never flushes the other tables), and `box update` never fails on it.
- Flood's install, run again over a user's Flood that already has an account, now logs in to it with the user's swizzin password, and stops that Flood with an error when the login fails, where it took any account there as the user's own: one made first by another local account kept driving the user's rTorrent.
- Syncthing's install generates its config with the master's login before its first start: it started with no login for a few seconds, every local account reaching its page on 127.0.0.1:8384.
- An install of Navidrome or Ombi that could not make the master its admin now fails before its lock, the app stopped and disabled, where it left the app running on 127.0.0.1 with its first-run admin open to any local account (behind nginx, the site password only guarded the nginx page). Navidrome's lock is no longer written then. A kept database that already has the master's admin (Navidrome's `.swizzin-open`, Ombi's existing user) is used as it is. The wait for their first start is now 5 minutes (Navidrome waited about 1 minute).
- jfa-go installed without nginx stays on 127.0.0.1 until its setup is done, like behind nginx: its setup page asks no login, and whoever reached port 8056 first picked the Jellyfin server and jfa-go's admin. The install shows the SSH tunnel to reach it, and the command that opens it to the network once the setup is saved.
- An install whose app could not get the master's login now fails before its lock, the app stopped and disabled, where it warned and then opened the app to the network with no login: Medusa, SickChill, SickGear, Mylar, NZBHydra, Bazarr, Syncthing, Sonarr, Radarr, Lidarr and Prowlarr (behind nginx too: other local accounts reach their port directly), and Emby and Jellyfin when their first-run wizard could not be finished, which left their admin to whoever came first. A login the kept data of an earlier install already has stays, with a warning, when swizzin cannot make it the master's (an encrypted `config.ini`). Once the cause in the log is fixed, `box install <app>` runs again; to give the app up, `touch /install/.<app>.lock && box remove <app>`. The waits for a first start before the login are now 5 minutes, so a slow server no longer ends there: Medusa, SickChill and SickGear waited 30 seconds for their config, NZBHydra, Emby, Jellyfin and the *arr apps 2 minutes.
- Behind the site password, nginx no longer passes the browser's `Authorization` header, which holds the user's name and swizzin password (for the master, also SSH and sudo), on to the app: a flaw in any app, or a script it runs, could read it, and ruTorrent saw every user's. nginx clears it for autobrr, Deluge, Flood, Jackett, The Lounge, Maintainerr, Medusa, Netdata, Netronome, Notifiarr, qui, SABnzbd, Shell In A Box, shinkro, SickGear, Webmin, Listenarr, Seerr, Sonarr, Radarr, Lidarr and Prowlarr (their API and calendar feed paths too, where the browser also sent it), and for Kavita, Komga, Navidrome and Ombi while their setup keeps the site password in front (qBittorrent and swizdash already had it cleared, NZBGet and transfer.sh get a login of their own). PHP no longer gets it either (`fastcgi_param HTTP_AUTHORIZATION ""`, so no `PHP_AUTH_USER`/`PHP_AUTH_PW`) in ruTorrent, its public share links, Organizr, LibreSpeed and the download listings' PHP location; ruTorrent gets the user's name as `REMOTE_USER`, which it already read first, so each user still drives their own rTorrent. The apps whose own login is that same password still receive it and check it, so the browser asks once: each user's Transmission (RPC login), Resilio Sync, the Calibre content server, Bazarr, Mylar, NZBHydra, SickChill, Syncthing, and Sportarr, Sonarr, Radarr, Lidarr or Prowlarr while set to Basic login (Forms, the *arr apps' default, no longer gets it). Webmin now shows its own login form after the site password, where it took the password nginx passed on; Medusa, SickGear, SABnzbd, Deluge and Jackett already showed their own login and still do. The bare paths behind the site password (`/rutorrent`, `/sonarr`, `/radarr`, `/lidarr`, `/prowlarr`, `/sportarr`, `/mylar`, `/medusa`, `/sickchill`, `/sickgear`, `/sabnzbd`, `/nzbhydra`, `/navidrome`, `/organizr`, `/librespeed` and the download listings such as `/rtorrent.downloads`) redirect to the path with its trailing slash before asking for it: their 401 made the browser keep the password for the whole site and send it to every app, those without the site password included. A browser that already did keeps doing so until it is closed. Existing servers: `box update` changes ruTorrent's confs, the download listings and the listings' PHP location; `box upgrade nginx` writes the other apps' configs again. After switching an *arr app or Sportarr to Basic login, or away from it, run `box upgrade nginx`: an app switched to Basic otherwise answers the site password with its own prompt again and again.
- `box adduser` refuses a name whose `/run/<name>` folder already exists while no account has that name (`php`, `lock`, `shm`, `postgresql`, `fail2ban`...): the user's tmpfiles entry took that folder over and emptied it at each boot, and `box deluser` deleted it. It also refuses a name whose `/etc/tmpfiles.d/swizzin-<name>.conf` or `/etc/sudoers.d/swizzin-<name>` exists for another purpose (`netdata`). `box deluser` deletes `/run/<user>` only when it belongs to that user (#393).
- Flood is installed in `/opt/flood`, built by the master with npm, owned by root, at the exact version of its latest release, and no longer with `npm install --global` as root, which let the package and its future dependencies run their install scripts as root and fetched whatever npm called latest. `box upgrade flood` puts a new release in place only when one exists, restarts every user's running Flood on it, and puts the previous one back, with the first user's Flood accounts file, when one does not answer. An install from before this change: `box remove flood` (the users' Flood accounts stay unless you ask), then `box install flood`.
- The apt repositories swizzin adds (NodeSource, Syncthing, Resilio Sync, Jellyfin, jfa-go, Plex, Tailscale, Webmin) can no longer replace or upgrade any package but their own app's: a file in `/etc/apt/preferences.d/swizzin-<name>` gives their other packages priority 1, so a repository taken over, or one that starts shipping a common package, can no longer replace `sudo`, `nginx` or any other package of the distribution. A repository taken over still controls its own app's package. Syncthing's pin, which put every package of its repository above the distribution's (990), is replaced by the same rule; its own package still comes from it, the newer one. `box remove` of the app deletes the file. Existing servers: `box update` writes NodeSource's (Node.js, which swizdash runs on).
- Medusa, SickChill, SickGear and Tautulli install their latest published release (Medusa `v1.0.29`, SickChill `2026.12.12`, SickGear `release_3.38.2`, Tautulli `v2.19.2` today), where they installed whatever their branch held at that minute. The checkout stays on its branch, so the app's own updater still offers what that branch gets next (Tautulli now clones its stable `master` branch, where GitHub's default is `nightly`). The install stops, with nothing left in `/opt/<app>`, when GitHub gives no release. A checkout kept by `box remove` is updated as before.
- NZBGet's installer comes from the latest release of `nzbgetcom/nzbget` on GitHub and is checked against the sha256 GitHub gives for it before it runs, at install and at `box upgrade nzbget`. It came from `nzbget.com/download/nzbget-latest-bin-linux.run`, unchecked. When the check cannot be made (GitHub's API out of reach or rate-limited), nothing is installed: try again later.
- fpm, which the rTorrent, libtorrent, Deluge and qBittorrent builds use to make their packages, is installed at a fixed version (1.18.0), with the exact versions of the gems it needs, in `/opt/fpm`, by the master with gem, owned by root, and run through `/usr/local/bin/fpm`. It was installed with `gem install fpm` as root, at whatever version was latest, so its gems ran their install steps as root. The next build replaces the old one and removes the root gem, with the gems it pulled in (arr-pm, backports, cabin, clamp, dotenv, insist, mustache, pleaserun, stud) and their commands, each kept when another gem still uses it.
- The system files swizzin writes for each user carry a `swizzin-` prefix: `/etc/tmpfiles.d/swizzin-<user>.conf`, `/etc/sudoers.d/swizzin-<user>` and `/etc/nginx/conf.d/swizzin-<user>.<app>.conf` (autobrr, Deluge, Flood, qBittorrent, qui, Transmission). They carried the bare user name, so a user named like a file a package or the admin put there overwrote it, or had it deleted by `box deluser`. (#393).
- The users' password files move from `/root/<user>.info` to a folder of their own, `/root/.swizzin/users/<user>.info` (root's only: folder 700, files 600), and only a file whose name `box adduser` accepts and that names that same user counts there. swizzin took every `*.info` file in `/root` for a user: an unrelated `test.info` became a user, with per-user services and a web login. The master's stays in `/root/.master.info`; `box chpasswd <master>` no longer writes a second copy. Scripts of your own that read `/root/<user>.info` must read the new folder (#393).
- The services swizzin writes run with `NoNewPrivileges=yes`: a flaw in an app, or a script it runs, can no longer become root through a setuid program (sudo, su, mount). Left out: Shell In A Box (its login runs su), rclone's mounts (fusermount3) and swizdash (sudo to its helper). The scripts these apps run for you (a torrent client's script when a download ends, autobrr's exec actions, the custom scripts of Sonarr, Radarr, Lidarr, Prowlarr, SABnzbd, NZBGet, Medusa, Tautulli, Bazarr) can no longer use sudo, su or another setuid program. Existing servers: `box update` adds it to rTorrent's and FileBrowser Quantum's units (`/etc/systemd/system/<unit>.service.d/swizzin-nnp.conf`), applied at their next restart; for another app, `systemctl edit <unit>` (autobrr@, bazarr, calibrecs, calibreweb, deluged@, deluge-web@, flood@, jackett@, jfago, kavita, komga, lounge, medusa, mylar, netronome@, nzbget@, nzbhydra, ombi, qbittorrent@, qui@, sabnzbd, shinkro@, sickchill, sickgear, sonarr, radarr, lidarr, prowlarr, resilio-sync, syncthing@, tautulli, transmission@, znc), add `[Service]` and `NoNewPrivileges=yes`, then `systemctl restart` it.
- Superstation's site password, shared with everyone who watches, is no longer the master's password, which also opens SSH and sudo. The install sets a random one: read it with `cat /root/.superstation-password`. A reinstall keeps it, and `box remove superstation` deletes it with the data. Existing server: `box remove superstation` (keep the data), then `box install superstation`, then give the new password to the people who watch: every player signs in again.
- transfer.sh, which serves public links, runs in the systemd sandbox Requestrr, Seerr and Uptime Kuma already use: the system and the homes are read-only to it, except its own `~/transfersh`. Existing server: `box remove transfersh` (keep the files), then `box install transfersh`.
- New installs turn off the usage statistics, analytics and crash reports these apps send to their publisher, or to Google, by default (#390). Existing servers keep them: running `box install` again does not apply it, do it by hand:
  - Tautulli: its Google Analytics event at each start (version, OS, the country of the server's address, the Plex server's ID). Unit setting `Environment=TAUTULLI_SYSTEM_ANALYTICS=0`, which beats `config.ini` and the first-run wizard's box. Existing server: `systemctl edit tautulli`, add `[Service]` and that line, then `systemctl restart tautulli`.
  - Sonarr, Radarr, Lidarr, Prowlarr: Sentry error reports (stack traces, log lines) and web UI analytics. Unit setting `Environment=<APP>__LOG__ANALYTICSENABLED=false`, which wins over `config.xml`. Existing server, for each: `systemctl edit sonarr` (radarr, lidarr, prowlarr), add `[Service]` and `Environment=SONARR__LOG__ANALYTICSENABLED=false` (the app's name in capitals), then `systemctl restart sonarr`. Not the Send Anonymous Usage Data box of its Settings > General > Analytics: swizzin drops that `config.xml` key when it rewrites the file behind nginx.
  - Bazarr: Google Analytics events (each subtitle download and its provider, versions). `[analytics]` `enabled = False` in the `config.ini` the install writes; a reinstall over the data `box remove` kept leaves the setting as it was. Existing server: untick Settings > General > Analytics.
  - Navidrome: its daily report to `insights.navidrome.org` (versions, hardware, library counts). `EnableInsightsCollector = false` in `navidrome.toml`. Existing server: add that line to `/home/<master>/.config/navidrome/navidrome.toml` as the master, above any `[section]` line, then `systemctl restart navidrome`.
  - Syncthing: crash reports to `crash.syncthing.net` after a panic; usage reporting stays opt-in. `<crashReportingEnabled>false</crashReportingEnabled>` in its `config.xml`. Existing server: untick Crash Reporting Enabled in its Actions > Advanced > Options.
  - Plex: crash reports to Plex. `sendCrashReports="0"` in `Preferences.xml`, written while Plex is stopped. Existing server: untick Send crash reports to Plex in its Settings > General (Show Advanced).
  - Resilio Sync (btsync): its anonymous usage statistics (OS, version, activity). `"send_statistics" : false` in `/etc/resilio-sync/config.json`. Existing server: add that line inside its outer `{ }`, then `systemctl restart resilio-sync`.
  - Kavita: its daily report to `stats.kavitareader.com` (install ID, versions, features used, library counts). Kept in its database, so set through its settings API once the install has made the master its admin; a reinstall over kept data leaves the setting as it was. Existing server: untick Allow Anonymous Usage Collection in its Server Settings > General.
- `box install netdata` turns off Netdata's anonymous usage statistics, on by default: the restart and crash reports Netdata sends at each start (machine ID, hardware), and the third-party trackers its dashboard loads in your browser. Existing server: `touch /etc/netdata/.opt-out-from-anonymous-statistics`, then `systemctl restart netdata`; running `box install netdata` again does not apply it.
- Behind nginx, Emby refuses every client but nginx (127.0.0.1) on its own port, 8096. Emby cannot choose the address it listens on, so that port answered the internet over plain HTTP next to `/emby/`, and Emby's login sent passwords there unencrypted. Its "Allow remote connections" setting is turned off, only `127.0.0.1/32` counts as its local network (an empty list counts every private network, a hosting provider's included), and it no longer reads `X-Forwarded-For` or `X-Real-IP`, which anyone could forge to pass for 127.0.0.1. The port stays open: Emby answers 403 there. Since every visitor now comes from nginx and looks local to Emby, the master's Emby account is hidden from its login screens, which would show it to anyone: type its name. An account the admin adds later shows there unless it is hidden too (its "Hide this user from login screens" setting). For the same reason the in-network easy password is turned off (`AllowLegacyLocalNetworkPassword`), and what Emby keeps for remote clients no longer applies through `/emby/`: a user's "Allow remote connection" off, remote bitrate limits. The settings go through Emby's API as the master, never `system.xml`: a value Emby refuses in that file makes it reset the whole file, its first-run wizard included. When Emby is stopped or refuses the master's swizzin password (`box chpasswd` does not change Emby's), the install warns and the port stays open. `box test emby` checks the setting behind nginx. `box remove nginx` turns remote connections back on; Emby still ignores `X-Forwarded-For`, and the master stays hidden. Emby apps and Emby Connect that reached the server on port 8096 must use `https://<your server>/emby` instead. Existing server: `box upgrade nginx`, or `bash /etc/swizzin/scripts/nginx/emby.sh` (#365).
- fail2ban, which every server has, bans for 1 hour an address that gives a wrong site password (nginx's login in front of most apps) 5 times in 10 minutes: an attacker could try passwords as fast as nginx answered. The ban covers nginx's ports (80, 443, 8444 and 10001-32001, where apps on their own HTTPS port such as swizdash listen), never SSH's, so an admin who mistyped keeps SSH to lift it: `fail2ban-client set nginx-http-auth unbanip <address>`. After `box chpasswd`, change the password in the phone apps and remote clients too: one that keeps trying the old one bans its whole connection, browsers included. Behind a proxy that hides the visitors' address (Cloudflare's proxied mode), nginx sees only the proxy's: turn the jail off with `enabled = false` in the `.local` file below. The server's own addresses are never banned, so apps that call each other through the site are not. The jail is fail2ban's stock `nginx-http-auth`, in `/etc/fail2ban/jail.d/swizzin-nginx.conf`, written by `box install nginx` and `box update`, deleted by `box remove nginx` (fail2ban would no longer start without nginx's log); change it in `/etc/fail2ban/jail.d/swizzin-nginx.local`, which `box update` leaves alone. `fail2ban-client status nginx-http-auth` lists the banned addresses. Organizr's own jail (new installs) never bans the server's own addresses either, where it skipped 127.0.0.0/24 only and replaced the addresses an admin's `jail.local` keeps from bans.
- Deluge's daemon accepts local connections only, where it took logins from every address on its daemon port, with no limit on password attempts. The web interface is not affected. For the Deluge desktop client of another computer (thin client), install with `DELUGE_REMOTE=yes`, or tick Preferences, Daemon, Allow Remote Connections in the web interface, then `systemctl restart deluged@<user>`; for a user added later, `DELUGE_REMOTE=yes box adduser <user>`, or tick the same box. Existing installs keep their setting: to close it, untick that box and restart, for each user (each has their own daemon). Not by editing `core.conf` while `deluged` runs: it writes its settings back over the file when it stops (#364).
- `box install plex` without a claim token (or when the claim fails) ends with a warning: until it is claimed, any other account on the server, or a machine on the same private network, can open the Plex server and claim it. It shows the SSH tunnel to claim it from your computer (#383).
- Dispatcharr closes its M3U, EPG and HDHomeRun links, which ask no login, to every address. By default it opened them to local networks, 127.0.0.1 included, so every account on the server could read the channel list and stream links; players use per-user Xtream Codes links (`get.php`, `xmltv.php`). The install (and `box upgrade dispatcharr` when the master has none) gives the master a random XC password, not their swizzin password, which these links would carry and log: read it with `cat /root/.dispatcharr-xc`; `box remove dispatcharr` deletes that file with the data. nginx keeps the XC addresses (`get.php`, `xmltv.php`, `player_api.php`, `/output/`, `/live/`, `/movie/`, `/series/`, `/timeshift/`) out of its access log. The HDHomeRun tuner (Plex, Jellyfin or Emby Live TV) shares that list and closes too: to reopen it, add the addresses that may use it to M3U / EPG in Settings, Network Access, which reopens the M3U and EPG links to them as well. A list the admin set there stays. Existing server: `box upgrade dispatcharr`, then `box upgrade nginx`, which stops nginx's access log from recording the playlist links and their password (#383).
- Netdata listens on a socket only nginx can open, `/run/netdata-web/netdata.sock`, instead of port 19999 of 127.0.0.1, where every local account could see the server's processes (with their command lines), users, disks and traffic without a password; nginx still lets in the master only. `box test netdata` checks that another account cannot open the socket. Existing server: `box upgrade nginx`, or `bash /etc/swizzin/scripts/nginx/netdata.sh` (#383).
- The qBittorrent and Deluge builds check the Boost 1.85.0 source archive against its sha256, now kept in swizzin next to the version; a mirror that gives another file is skipped for the next one (#376).
- `box install nextcloud` checks the server archive against the `.sha256` file Nextcloud publishes next to it (`release_sum_ok`) before extracting it (#376).
- `box install sonarr`, `radarr`, `lidarr` and `prowlarr` download the release file their update server lists as the newest, and check it against the sha256 it gives for it in the same answer, where they downloaded its "latest" link unchecked. A corrupted or swapped file stops the install (#376).
- Gotify, FileBrowser Quantum, Emby, Jackett, Ombi, Kavita, Sportarr, Requestrr, NZBHydra, Bazarr and kepubify (installed with calibre-web) check their download, at install and upgrade, against the sha256 GitHub gives for each release file (its `digest`, through the new `release_digest_ok`): they publish no sums file. A corrupted or swapped file, or a release file GitHub has no sha256 for, stops the install or upgrade before anything is replaced. Like the sums files, it cannot catch a release whose publisher account was taken over (#376).
- autobrr, Netronome, qui, shinkro, Navidrome, qbittorrent-cli (in the qBittorrent build) and uv (in the Dispatcharr build) check their download against the sha256 that their release publishes, as Komga, Notifiarr and transfer.sh already did, now through one shared check (`release_sum_ok`). A corrupted or swapped file stops the install or upgrade (qbittorrent-cli: qBittorrent is built without it, with a warning). It cannot catch a release whose publisher account was taken over, which swaps both. The apps whose GitHub release has no sums file are checked against GitHub's own sha256 instead (the `release_digest_ok` line above).
- `box install netdata` needs nginx, as LibreSpeed does. Netdata has no login, and without nginx it listened on port 19999 of every address, showing the server's processes, users, disks and traffic to anyone, with no warning. A server that has Netdata without nginx: install nginx (`box install nginx` moves Netdata to 127.0.0.1) or remove Netdata.
- nginx no longer serves `/organizr_db`, the folder of Organizr's database: `location /organizr` also matched it, and anyone with the master's site password could download `orgdb.db`, with every Organizr user's password hash and API key. On a server with Organizr, `box upgrade nginx` writes the new config (it also rewrites the rest of nginx's config, hand edits included); `chmod 700 /srv/organizr_db` keeps the database from the server's other accounts, which new installs now do.
- The installs of Tautulli, calibre-web, The Lounge and jfa-go make their folder under `/opt` readable by the app's own account only. Every local account could read Tautulli's Plex token and API key, calibre-web's admin hash and mail settings, the bcrypt hash of the master's password in The Lounge, and jfa-go's Jellyfin admin login. On a server that has them: `chmod 700 /opt/tautulli /opt/calibreweb /opt/lounge /opt/jfago` (for the ones installed).
- ruTorrent's share links (the file manager's share plugin): tokens come from a secure random source instead of `rand()`, which a user could predict from the tokens they see; deleting a share only accepts a share file name, where a logged-in user could post `../` paths to delete files outside their share folder. `box update` replaces the installed plugin; existing links keep working, and share limits set by hand in its `conf.php` go back to swizzin's.
- ruTorrent's share links are encrypted and signed (libsodium `secretbox`, a random nonce per link) instead of AES-CBC with a fixed IV and no check: part of a link could be rewritten, and sharing the same file always gave the same link. A changed link is refused like an unknown one. The password of a password-protected share is kept as a `password_hash` (bcrypt): it was the key of an encrypted value in the share's file on the server, which anyone reading that file could test passwords against very quickly. **Share links made before this update stop working** (they answer "No such file or it expired"), and so does the password of password-protected shares made before it: after `box update`, delete those shares in ruTorrent's file manager and share the files again (#339).
- `box adduser` and `box chpasswd` read the password from `BOX_PASSWORD` (`BOX_PASSWORD=<password> box adduser <user>`), and `setup.sh` passes the master's password that way. Given as an argument, a password shows in the process list, which every local account can read, for as long as the command runs. The argument still works.
- `box install rclone` downloads rclone's release archive and checks it against the release's `SHA256SUMS`, where it ran rclone.org's install script as root unchecked. It installs on amd64 and arm64 only, like the other downloaded binaries.
- `box adduser` refuses system accounts (uid outside `UID_MIN`-`UID_MAX` of `/etc/login.defs`, such as backup, mail or nobody) and names that exist only as a group (staff, docker, plugdev), and stops when the account cannot be created, before writing anything. `box deluser` refuses system accounts too. A system account became a swizzin user with a web login and per-user apps; a group name made the account creation fail while the password file, web logins and sudo rule were written and "User created" was printed (#322).
- `box chpasswd` only changes the password of a swizzin user: `box chpasswd www-data` (or root, or any other account) made it a swizzin user with a web login and per-user apps. On a server where this happened, clean up by hand, never with `box deluser` (it would delete the account itself, which now refuses): delete `/root/<account>.info`, the account's line in `/etc/htpasswd`, `/etc/htpasswd.d/htpasswd.<account>`, `/etc/tmpfiles.d/<account>.conf` and `/etc/nginx/conf.d/<account>.*` (`box update` leaves these under their old names: a system account is no swizzin user), disable the `<app>@<account>` units, and set that account's password again: `box chpasswd` changed it (#322).
- Jellyfin behind nginx trusts nginx (127.0.0.1) as a proxy, so it sees each client's real address. It took every client for a local one: a user with remote access turned off could still log in from the internet, and remote bitrate limits did not apply. `box remove nginx` takes the setting out again. Existing server: `box upgrade nginx`; if "Allow remote connections to this server" is off in Jellyfin's Networking settings, turn it on first, or nobody can log in through `/jellyfin/` any more (#332).
- Flood keeps each user's port in a file owned by root, `/etc/systemd/system/flood@<user>.service.d/swizzin-port.conf`. systemd read `~/.config/flood/env` as root, and a user could make it read other files into their Flood's environment. `box deluser` deletes a user's drop-ins. A Flood installed before this change keeps its unit, which still reads `~/.config/flood/env`, and the Flood of a user added later does not start: for each user, write `[Service]` and `Environment=FLOOD_PORT=<port from their ~/.config/flood/env>` to that drop-in, delete the `EnvironmentFile=` line of `/etc/systemd/system/flood@.service`, then `systemctl daemon-reload` and `systemctl restart 'flood@*'`. `box remove flood` would also delete every user's Flood settings (#335).
- The Transmission web interface keeps nginx's `X-Frame-Options` and `X-Content-Type-Options` headers: an obsolete `Front-End-Https` header in its location removed them, so another site could show it in a frame and trick a logged-in user into clicking in it. Existing server: `box upgrade nginx` (#331).
- qBittorrent, Deluge, Transmission and autobrr no longer set up a user with an empty password when the user's password file (`/root/.swizzin/users/<user>.info`) is missing or empty: they warn and skip that user, and set up the others. Netronome stops its install in that case (#340).
- Gotify and FileBrowser Quantum no longer give the master's account an empty password when `/root/.master.info` is missing or empty: the install warns, Gotify keeps the random password it starts with, and `box chpasswd` sets the real one. Organizr stops its install when `/root/.master.info`, which it reads, is missing or has no password, where it made its admin with an empty password (#349).
- Every app behind nginx gets the client's own address in `X-Forwarded-For`: the shared proxy settings (`/etc/nginx/snippets/proxy.conf`), the *arr apps and autobrr, Bazarr, calibre-web, FileBrowser Quantum, Gotify, Jellyfin, jfa-go, Kavita, Komga, Maintainerr, Medusa, Navidrome, Netdata, Netronome, Notifiarr, Ombi, qBittorrent, qui, Requestrr, shinkro, Sportarr, swizdash, Flood's API, Syncthing, Transmission and Uptime Kuma, as Resilio Sync, Dispatcharr, Listenarr, Seerr and Superstation already did. nginx kept the header the client sent and added the real address after it (autobrr, Flood's API, Netronome and qBittorrent got the client's header untouched): an app that takes the first address of that list (Uptime Kuma once its Trust Proxy setting is on, and others) could be given any address in its login and connection log lines or its local-address checks. A server with another proxy in front of nginx (a CDN, a second nginx) now shows that proxy's address in the apps. Existing server: `box upgrade nginx` (#367).
- Behind nginx, the API and calendar feed locations of Sonarr, Radarr, Lidarr, Prowlarr and Sportarr, which nginx opens without the site password, give the app the client's own address in `X-Forwarded-For` and `X-Real-IP`. nginx passed on the headers the client sent, so with "Authentication: Disabled for Local Addresses" set in the app, a client could claim a local address and skip its login. Existing server: `box upgrade nginx` (#331).
- Installed on a server that has nginx, autobrr, qui, Netronome, shinkro, qBittorrent, Tautulli, SABnzbd, calibre-web and Resilio Sync listen on 127.0.0.1 from their first start, as Deluge and Transmission already did. They started on every address and only moved to 127.0.0.1 when their nginx script ran a little later, or stayed there when that move failed (it only warned): meanwhile their own port answered the network without the site password, over plain HTTP, and calibre-web with its default `admin`/`admin123` login. Their nginx scripts still move an app installed before nginx; servers that already have them are not affected. Shell In A Box now gets its nginx settings before swizzin starts it; the few seconds when its package, like Webmin's, starts it on every address while it installs are closed by the first-start change below (#358) (#337).
- qBittorrent no longer asks the router (UPnP / NAT-PMP) to open its web interface port to the internet: new users get `WebUI\UseUPnP=false`. Existing users keep their setting: untick "Use UPnP / NAT-PMP to forward the port from my router" in qBittorrent's Options > Web UI (#337).
- vsftpd refuses TLS 1.0 (and SSL 2 and 3): `ssl_tlsv1=NO`. vsftpd 3.0.5 (Debian 13, Ubuntu 24.04 and 26.04) also refuses TLS 1.1 by default; vsftpd 3.0.3 (Debian 12) has no setting for TLS 1.1. Existing server: add `ssl_sslv2=NO`, `ssl_sslv3=NO` and `ssl_tlsv1=NO` to `/etc/vsftpd.conf`, then `systemctl restart vsftpd`; an FTP client that only speaks TLS 1.0 can no longer connect (#337).
- ZNC's `znc` service account gets no login shell (`/usr/sbin/nologin`), where it had `/bin/bash`. Its password was already locked. Existing server: `usermod -s /usr/sbin/nologin znc` (#337).
- Medusa, SickChill, SickGear, NZBHydra, Sonarr, Radarr, Lidarr, Prowlarr, calibre-web, Jellyfin, Emby, Shell In A Box and Webmin answer no other machine during their first start, until the install has set their login and address. They started on their defaults, on every address with no login (Jellyfin and Emby with their setup wizard, Sonarr and the others letting the first visitor create the admin account, calibre-web with `admin`/`admin123` without nginx), for a few seconds to two minutes, even with nginx. A systemd drop-in, `/etc/systemd/system/<unit>.service.d/swizzin-firststart.conf` (`IPAddressDeny=any`, `IPAddressAllow=localhost`), is written before the first start (for Jellyfin, Emby, Shell In A Box and Webmin before their package starts them) and deleted at the end of the install, the app then restarted. Accounts on this server can still reach the app on 127.0.0.1 in that window, and outgoing connections are blocked too, so an app's first update check or metadata download waits for the restart. When the login step fails, the install warns and the app is opened as before. Behind nginx, Jellyfin, Emby and calibre-web, whose nginx location has no site password, get it only once their wizard or admin password is done, since nginx reaches them from 127.0.0.1. An install that stops midway stops the app and leaves the drop-in, so the app, still enabled, stays closed to the network if it starts again at boot: running the install again deletes it, and so does `box remove`; `box test` warns about one left behind. On a server without cgroup v2 (some containers) systemd ignores the drop-in: the install warns. Servers that already have these apps are not affected (#358).
- `box upgrade nginx` no longer serves Organizr's database (`/organizr_db`: user hashes, API keys) and settings without a password while it runs. It deleted every app's nginx config first and wrote them back one by one, while ruTorrent's nginx script reloaded nginx midway: until Organizr's config was back, the main site served `/srv` as plain files. Each config is now deleted just before its script writes it again, no ruTorrent reload happens while `box install nginx` or `box upgrade nginx` writes every config, and the main site refuses `/organizr_db` and `/organizr/data/config` even without Organizr's config. Existing server: `box upgrade nginx` writes that refusal.
- ruTorrent refuses a request sent by a page of another site (its `$enableCSRFCheck`, which swizzin wrote off): behind the site password, which the browser sends again by itself, such a page could post to ruTorrent and drive the user's rTorrent. A POST whose `Origin` (or `Referer`) does not name the site's host gets 403. API clients, which send neither (Sonarr, Radarr, Lidarr, autobrr, qui, Transdroid, nzb360), keep working: nginx gives ruTorrent's PHP the site itself as `Referer` for a request without `Origin` or `Referer` (`/etc/nginx/conf.d/swizzin.rutorrent-referer.conf` and a line in `/etc/nginx/apps/rutorrent.conf`); a browser always sends `Origin` with a cross-site POST. `box update` puts the nginx side in place, reloads nginx, then turns the check on in `/srv/rutorrent/conf/config.php` (that line only); if nginx refuses it, the check stays off and the next `box update` tries again. `box test rutorrent` also checks that a request from another site gets 403.
- The logins of Emby (and its password reset), Jellyfin and Requestrr, which check the master's password themselves behind nginx without the site password, take 10 tries a minute per address (a burst of 10), then answer 429 (`limit_req` zone `swizzin_login`, part of nginx's base config in `/etc/nginx/conf.d/swizzin.login-limit.conf`): nothing limited them, and fail2ban only reads nginx's site password failures. The rest of each app is not limited. Tautulli, calibre-web, Dispatcharr, Uptime Kuma, FileBrowser Quantum and Superstation already limit their own logins. Behind a proxy that hides the visitors' addresses (Cloudflare's proxy, a tunnel), every visitor counts as one address. Existing server: `box upgrade nginx`.
- fail2ban bans for 1 hour an address that gives a wrong FTP password 5 times in 10 minutes (jail `vsftpd`, `/etc/fail2ban/jail.d/swizzin-vsftpd.conf`, fail2ban's own vsftpd filter on `/var/log/vsftpd.log`), never the server's own addresses: FTP logins take the master's password, also their SSH one, and nothing limited them. `box remove vsftpd` deletes the jail. Existing server: `box remove vsftpd`, then `box install vsftpd` (it rewrites `/etc/vsftpd.conf`; the users' files are not touched).
- Once the site has a Let's Encrypt certificate, nginx sends `Strict-Transport-Security: max-age=15552000` (6 months, this host only: no `includeSubDomains`, no `preload`), on the main site and the apps on their own HTTPS port: a browser that has visited goes straight to HTTPS, so a link or address typed without `https://` is no longer sent over plain HTTP first. Never with the self-signed certificate. `box install letsencrypt` turns it on. Existing server with a certificate: `box upgrade nginx`. It cannot be taken back from browsers: after `box remove nginx`, or back on the self-signed certificate, a browser that saw it refuses the site, with no way past its warning, for up to 6 months after its last visit, until a valid certificate is back.
- `box install vsftpd` no longer lets vsftpd run on Debian's own config, plain FTP without TLS, between the package install and swizzin's config: the service is masked while apt installs it, and unmasked once `/etc/vsftpd.conf` is written, or when the install stops.
- Ombi runs in its own `ombi` group instead of `nogroup`, which other services, Tautulli among them, share: they could read Ombi's databases in `/etc/Ombi`, which hold the Plex and *arr API keys. New installs, and `box upgrade ombi` once a new Ombi release is out, make the group (the account's primary group too, for an account from Ombi's old apt package) and give `/etc/Ombi` to it; when that fails, the upgrade stops before changing the service. Existing server, now: `getent group ombi || addgroup --system ombi`, `usermod -g ombi ombi`, `chgrp ombi /etc/Ombi`, `sed -i 's/^Group=nogroup$/Group=ombi/' /usr/local/lib/systemd/system/ombi.service`, then `systemctl daemon-reload && systemctl restart ombi`.
- An unattended ZNC install (no terminal) stops with an error when it finds no master password, where it gave ZNC's admin an empty one.
- Bazarr's config folder, which holds the Sonarr and Radarr API keys and its login hash, is private from its creation, where every account could read it until the end of the install.
- `box adduser` and `box chpasswd` no longer pass a generated password to whiptail as an argument, where every account on the server could read it in the process list: it is shown from a file only root can read.
- Web logins (`/etc/htpasswd`, `/etc/htpasswd.d/*`) are stored with SHA-512 crypt instead of apr1-MD5, which is quick to crack; the master's line is also their SSH and sudo password. `box update` rewrites the existing lines from each user's stored password, only where it still matches: a line set by hand stays as it is, `box chpasswd <user>` rewrites it.
- Messages print file and user names as they are: a `\033` in a name a user chose was turned into a code for the terminal of root. Only `\n` and `\t` are still read in messages.
- The sudo rules swizzin writes run their commands as root only, where they allowed any account, and the web server's quota rule allows `quota -wu <user>` only, the call of ruTorrent's disk space plugin. `box update` writes the existing rules again, through visudo, where they still have the old form.
- Root no longer runs `chown -R` over folders an app's account writes, where a link the account planted would hand it a system file: Bazarr's kept data, Medusa's kept checkout, The Lounge's home (`/opt/lounge`), Organizr's folders (also at each `box upgrade nginx`), a Plex library kept by `box remove`, and the folder a failed install of SABnzbd, Sonarr, Radarr, Lidarr or Prowlarr left, which the next install now deletes as its owner first. Nothing to do on existing servers.
- Tautulli runs with a group of its own, `tautulli`, where it shared `nogroup` with other services, and a reinstall over the folder `box remove` kept no longer runs `chown -R` as root over it. Existing server: `addgroup --system tautulli && usermod -g tautulli tautulli && sed -i 's/^Group=nogroup$/Group=tautulli/' /etc/systemd/system/tautulli.service && systemctl daemon-reload && systemctl restart tautulli`.

### Fixed
- `setup.sh` and `box` run under `umask 022`, whatever umask root has: under a hardened one (`umask 077`), folders nginx reads (`/etc/htpasswd.d`, `/srv/fancyindex`, ruTorrent's settings) were created for root only, so ruTorrent and the apps limited to one user's login answered 500, and the download listings lost their theme. The files swizzin writes with a password keep their own mode; what `--post-command` creates now follows 022 too. A server set up or changed under such a umask: `box update`, then `chmod 755 /install /etc/htpasswd.d /etc/nginx/apps /srv/fancyindex`, and with ruTorrent `chmod 755 /srv/rutorrent/conf/users /srv/rutorrent/share/{settings,torrents}`; an app that still fails: `box remove` it (keep its data when asked), then install it again (#434).
- Gotify's service fails a system call its sandbox refuses instead of being killed by it (`SystemCallErrorNumber=EPERM`): before systemd 255 (Debian 12), any call newer than systemd stopped Gotify. Existing servers: `box update` adds it in a drop-in (`/etc/systemd/system/gotify.service.d/swizzin-syscall-errno.conf`), applied at Gotify's next restart, unless the admin already set it.
- `box upgrade swizdash` now goes through the same release swap as the other apps: while swizdash runs, it keeps the previous release until the new one serves the dashboard page on its socket, as nginx asks for it, and puts the previous release back with its usage history (the charts, `/var/lib/swizdash/history.db`, copied first) when the new one does not answer within a minute. It deleted the previous release at once and started the new one unchecked: a release that failed to start left the dashboard down, with no way back but a new pin. The nginx config is written once the new release answers, so a release put back keeps the config written for it; when it cannot be written, swizdash is stopped, as before. A release swap that fails on an app started by its socket now names the service's journal (#424).
- The copy of the club-QuickBox theme that swizzin installs when GitHub cannot provide it (`sources/vendor/club-QuickBox`) is now the fork's current `main`, theme 2.7.3 with its fixes. These fixes cover Save in Settings, which lost the settings of several plugins when the retrackers plugin is loaded; the Create and Add torrent dialogs and the task window (Media Info, screenshots, unpack); the category of tracker searches; column widths, the Peers, General and Chunks tabs and the status bar; the keyboard in lists and dialogs; phones and narrow windows; text contrast; and the drop overlay with ruTorrent's filedrop plugin. The copy was at 2.7.2. An install that reaches GitHub already got the current theme. Existing servers get it from GitHub with `box update`, also when they run the kept copy.
- A Deluge or qBittorrent build keeps the libtorrent already installed only when it is the pinned release of the branch chosen (`LIBTORRENT_VERSION`), where any version above a minimum was kept: choosing RC_2_0 over an installed 1.2 kept the 1.2. Without `LIBTORRENT_VERSION`, an upgrade keeps the branch the installed build has (2.0 stays 2.0), where it built 1.2 whenever the admin did not keep the installed one.
- `box upgrade rtorrent` to an rTorrent 0.16 release upgrades ruTorrent first when it is older than 5.3.24, and stops before touching rTorrent when that fails. It switched rTorrent first, then only warned below ruTorrent 5.3.9, while ruTorrent 5.3.12 to 5.3.24 fixed what 0.16 changed (the XML-RPC size limit 0.16.22 refuses, finished times, fast resume, retrackers, old command names that got past the proxy's refusals): a server with an older ruTorrent ran it against rTorrent 0.16.28 with no warning.
- `box upgrade deluge` no longer removes the libtorrent Python binding before installing the new one: a failed install left Deluge running, but unable to start again until the next upgrade.
- `box upgrade deluge` with the distribution's version upgrades the distribution's Deluge in place, and over a build swizzin made puts that build back when the distribution's packages cannot be installed; going the other way, a build whose package fails puts the distribution's Deluge back. It removed Deluge first both ways, and a failed install left no Deluge for the next restart.
- `box upgrade qbittorrent` with the distribution's version installs it over the one in place, a build swizzin made included, where it removed qBittorrent first: a failed install left the users with no qBittorrent at their next restart.
- Netdata's page answered 502 after `box upgrade nginx`, or any other run of its nginx script: rewriting its socket folder's boot entry reset the folder's ACL mask, so nginx could no longer reach the socket. The entry now sets the mask itself. Existing server: `box upgrade nginx` (#412).
- Running `setup.sh` again after a failure keeps the master the first run created: it takes its name and password from `/root/.master.info` and no longer creates or changes it. Given another name (`--user`, `user=` in an `--env` file), it stops before touching any user, and says to use `box adduser <name>`: it made a second master, which took `/root/.master.info`, while the first kept sudo, its web login and its apps but left swizzin's user list, where `box deluser` could not find it. Given the same name with another password, it keeps the old one and says so: it changed the system and web password but not the apps', which no longer matched. To change it, `box chpasswd <master>`. It also clears the app lists a failed run left in `/root/results` and `/root/results2`, whose apps the next run installed along with the ones asked for.
- SickGear starts again: its install put Cheetah in its Python environment as `cheetah3`, which SickGear removes at each start before refusing to run without `CT3`, so the service restarted in a loop. Existing server: `/opt/.venv/sickgear/bin/pip install CT3` as the user who owns `/opt/sickgear`, then `systemctl restart sickgear`.
- `box install medusa`, `sickchill` and `sickgear` refuse to install while one of the other two is installed, and name it: all three listen on port 8081. They stopped and disabled the other one, which stayed installed, its lock and `box test` included, and took the port back whenever started again. `MEDUSA_DISABLE_OTHER`, `SICKCHILL_DISABLE_OTHER` and `SICKGEAR_DISABLE_OTHER` are gone. To switch: `box remove <the installed one>`, then `box install <the other>`.
- A new app no longer gets the port of an app that is stopped. `port`, which picks a random free port at install, only skipped the ports open at that moment: an app that was stopped, or whose service had not started yet, could have its port handed to the next one, which then failed to start, or took the other's traffic. It now also skips the ports it handed out before, kept in swizdb (`/var/lib/swizzin/db/ports/<port>`, holding the app's name) until `box remove <app>` or a failed `box install <app>` releases them, and the ports nginx's configs name (`listen`, `127.0.0.1:<port>` in `proxy_pass` and upstreams), which covers the apps installed before this version behind nginx. `box deluser` releases the ports of the user's instances that nginx served (#393).
- `box test` checks the login of their own that Medusa, SickChill, SickGear, Mylar, Jackett and ZNC's web admin have behind the site password: a request without it on their port, which every local account reaches, and the network after `box remove nginx`, must be refused (401, 403 or a redirect to the login page). `box test lounge` fails when The Lounge is in public mode, where anyone gets in without an account. Their tests only checked that the app answered.
- `box remove nginx` removes LibreSpeed, which only nginx serves and which keeps no data, as it removes ruTorrent, and says to run `box install librespeed` after `box install nginx`. It left LibreSpeed's lock and files in `/srv/librespeed` with no word: the app showed as installed and could not be reached. Existing server where nginx was removed: `box remove librespeed`.
- `box test emby` fails while Emby's first-run wizard is open, in which its first visitor creates the admin account (the install finishes it with the master's login, and fails when it cannot). `box test jfago` warns, where it only logged it, while jfa-go's setup is not done and its login cannot be checked.
- `box test` checks that the apps whose own login is the only one, with no site password in front, refuse a request without it on their own port, which every local account reaches: Gotify, Navidrome, Komga, Kavita, FileBrowser Quantum, Emby, Jellyfin (which also catches its first-run wizard left open), jfa-go once its setup is done, Seerr, Sportarr's API (which nginx opens without the site password), and transfer.sh's uploads, which only nginx may send. They only checked that the app answered, so an app whose login was off passed. CONTRIBUTING said these tests should check it.
- `box test librespeed`, `rutorrent` and `organizr` fail without nginx, which alone serves these apps: their only check through nginx skipped with a warning, so LibreSpeed's and ruTorrent's tests passed with nothing checked. `box test nextcloud` shares the check (`require_nginx`).
- `box test` of autobrr, qui, qBittorrent, Deluge, deluge-web, rTorrent, ruTorrent, Transmission and Flood fails when the app is not set up for the master, whom the install always sets it up for: it skipped every user whose config file was missing, the master included, so an install that failed for every user passed `box test` and showed as passed in `box status`. Another user without the file is still skipped, with a warning: their setup failed, and `box adduser` warned. `box test wireguard` fails when no user has a tunnel, where it passed with nothing checked.
- `box test` checks that the service of each app is enabled, so it starts again after a reboot (for a per-user app, the user's instance): most tests only checked that it was running, so an app someone had disabled passed its test, and `box status`, until the next reboot left it stopped. Fix such an app with `systemctl enable <unit>`.
- `box upgrade calibre` restarts the Calibre content server, which kept running the old code.
- `box install calibrecs` starts the content server only once the Calibre library exists (its `metadata.db`), and otherwise says how to start it; it restarted every 10 seconds without a library.
- `box remove calibreweb` stops calibre-web before deleting its code, deletes its code and venv as the calibreweb account, and gives calibre-web's books back to the library's owner without walking the library with `chown -R`.
- `box upgrade notifiarr` and `box upgrade transfersh` put the previous release back through the shared swap when the new one does not start; Notifiarr also gets back the copy of its `notifiarr.conf`.
- Root no longer runs `chown -R` on folders a user can write to: Python app venvs (only the folder is handed over), the builds of Seerr and Uptime Kuma, and the SickChill and SickGear checkouts that `box remove` kept.
- `box test rclone` checks that `rclone version` runs, so a broken install fails even without a gdrive remote; `box test znc` checks the first listening port of `znc.conf`, where two listeners made it fail; `box test nextcloud` fails without nginx, which Nextcloud cannot be reached without, where it passed without checking anything.
- The README Quick Start installs this fork (git clone, then `setup.sh`); its one-liner installed upstream swizzin. The README lists `setdisk`.
- `box install wireguard` sets the owner and mode of `/etc/wireguard` itself only: on a server that already had that folder, it made every file in it executable and owned by root. The `wg<uid>.conf` files it writes, which hold the server's private key, are mode 600 instead of 644 (#384).
- `box remove rtorrent` removes ruTorrent and Flood first, and stops when one of them cannot be removed: rTorrent and its lock stay, and `box` reports the failure. It went on and removed rTorrent, leaving ruTorrent installed with errors on its page. `box remove calibre` likewise stops, Calibre kept, when the Calibre content server cannot be removed (#375).
- A new Transmission user's peer port skips the ports already listening and each user's WireGuard port (50000 + uid): from uid 1314 the two could get the same UDP port, and the second to start failed. Setting up WireGuard for a user warns when that port is already taken. Existing users keep their port (#370).
- rTorrent's package removal (`box remove rtorrent`, `box upgrade rtorrent` and its rollback) and rtx's spectrogram plugin (sox) go through swizzin's apt functions: an apt failure now stops with its errors, where it went unnoticed and the upgrade or removal carried on (#370).
- `box remove delugeweb` says that Deluge's web interface goes with Deluge (`box remove deluge`), where it told the admin to remove it by hand. Its lock only lets `box test delugeweb` run; when Deluge is already gone, `box remove delugeweb` deletes that lock (#371).
- `box remove deluge` and `box remove qbittorrent` remove their packages through apt, as the rest of swizzin does, where `dpkg -r` hid every failure. `box remove qbittorrent` also removes `zlib-ng`, which its install adds with `qt6-swizzin` and left behind (its library folder in `/opt/local` and its `ld.so.conf.d` entry). Existing server that removed qBittorrent: `apt remove zlib-ng` if `dpkg -l zlib-ng` lists it (#370).
- `box install quota` on Ubuntu no longer installs `linux-image-extra-virtual`, which on a cloud kernel (AWS, Azure, Google Cloud...) added the generic kernel, booted from the next restart. It installs nothing more when the running kernel has the quota module (`quota_v2`), the extra modules of the running kernel (`linux-modules-extra-<version>`) when that is where it is, with the flavour's own metapackage (`linux-modules-extra-aws`, `-azure`, `-gcp`) when it follows the same kernel as the installed `linux-image-<flavour>`, so the next kernels get theirs too (else it warns to install them after each kernel upgrade), and otherwise stops before changing `/etc/fstab`, on any distribution, where it went on and left quotas off. A server that already got the generic kernel this way keeps it: remove it with apt if you do not want it (#370).
- `box install rclone` installs `fuse3` instead of `fuse`. On Debian 12 and Ubuntu 24.04 `fuse` is the old FUSE 2, and installing it removed `fuse3` along with every package that needs it (`sshfs`, for example) without asking; on Debian 13 and Ubuntu 26.04 `fuse` only pulls in `fuse3`. The mount unit stops with `fusermount3`. Existing installs keep working as they are; `box remove rclone && box install rclone` writes the new unit (#370).
- `box install calibreweb` and `box remove rtorrent` answer their last questions from the environment: `CALIBREWEB_INSTALL_CALIBRE=no` installs calibre-web without Calibre when neither Calibre nor the library exists, `RTORRENT_REMOVE_CONFIRM=no` stops `box remove rtorrent` when ruTorrent or Flood is installed, which it removes too (a no, given there or at the question, says what was kept and is no longer reported as "rtorrent removal failed"); `yes` answers yes. Without a terminal, both took yes with no way to answer no (#369).
- calibre-web installs and starts again: its Google Drive packages (PyDrive2) need a cryptography older than the one calibre-web 0.6.28 requires, so pip picked an old pyOpenSSL that crashed calibre-web at start ("module 'lib' has no attribute"). The install no longer adds PyDrive2, so calibre-web turns its Google Drive support off, and `box update` removes PyDrive2 and pyOpenSSL from a calibre-web whose pyOpenSSL no longer loads, then restarts it (#351).
- `box update` stops with "Failed to update from git" when `git fetch` fails (GitHub unreachable), and points to `box update --dev` to run the local update scripts anyway. It used to reset to the copy of `origin/master` already on the server and report the repository as updated. The fetch also takes a release tag moved on GitHub.
- `box adduser` refuses a name ending in `$`, which `box deluser` could not delete (an existing one is removed by hand with `deluser`); the error message already said no special characters.
- A port used only by an IPv6 socket (`[::1]:3000`, `[::]:3000`) could be handed out again to the next app installed, and the one that started first at boot kept it (#323).
- rTorrent gives each new user a block of 101 ports from 33000 up that nothing listens on and that no other user's rTorrent or Transmission uses (about 300 blocks). The random range of 1501 ports could overlap another user's (about one time in ten), Flood's or the 10000-32001 apps'. Existing users keep their range (#323).
- Deluge picks a free daemon port and web port for each new user, instead of random ones that could be another app's or another user's. Existing users keep their ports (#323).
- `box remove nginx` drops swizzin's domains from acme.sh, and acme.sh itself when it renews nothing else. It went on trying every day to renew a Let's Encrypt certificate into the deleted `/etc/nginx/ssl`. To get a certificate again: `box install nginx`, then `box install letsencrypt` (#330).
- `box upgrade nginx` no longer empties `/etc/nginx/conf.d`: files put there by hand stay, and `swizzin.gzip.conf` (compression of scripts, styles and data), lost by an earlier upgrade, is written again. Run `box upgrade nginx` once to get it back (#330).
- Installing the Calibre content server no longer adds an `X-Forwarded-For` header to every other app's nginx location, which then stopped sending nginx's default proxy headers. Existing server: `box upgrade nginx` (#331).
- `box remove wireguard` removes only swizzin's tunnels (`/etc/wireguard/wg<uid>.conf`) and the packages and folder its install added, where it deleted all of `/etc/wireguard` and purged wireguard, wireguard-tools and qrencode, tunnels and packages the admin had before included. An install from before this change keeps its packages on remove: `apt purge wireguard wireguard-tools qrencode` if nothing else uses them (#324).
- `box update` adds Debian's non-free component when the sources file already lists non-free-firmware (what `apt modernize-sources` writes on Debian 13): it was never added, so rar, unrar and the apps that need them did not install. The rewritten sources file keeps its own mode instead of becoming readable by root only (#325).
- Moving to a new Node.js major version (`box update`, or an install that needs Node.js) upgrades the nodejs package only, where it ran a full `apt-get upgrade` that also upgraded and restarted the server's other services. Maintainerr, Seerr and Uptime Kuma are then checked, and a warning asks for `box upgrade <app>` when their native modules no longer load (#326).
- Navidrome installs and upgrades to the latest stable release: it could pick a pre-release or a tag with no files to download. It stops with an error when GitHub cannot be reached (#334).
- When an upgrade of Listenarr, Uptime Kuma or Superstation installed a version that did not start and there was no copy of the data, the broken version was kept, the previous one deleted and "upgraded" printed; the upgrade now stops with an error and keeps the previous version in `/opt/<app>.old`, and a failed move no longer leaves the service stopped. The NZBHydra upgrade extracts the new version next to the running one: a failed extraction leaves it in place, and `box remove nzbhydra` also deletes the folders an interrupted upgrade leaves. Listenarr and Uptime Kuma now name their database copies `<file>.<version>.bak`: older copies (`listenarr.db.bak*`, `kuma.db.<version>.bak-wal`, `-shm`) can be deleted by hand (#328).
- `box test`, the "wait until it answers" checks of Listenarr, Sportarr, Requestrr, Notifiarr, Superstation, Dispatcharr, Uptime Kuma and the *arr apps, every file an install, upgrade, remove or build downloads (the files that the calibre and acme.sh installers fetch themselves aside), the Plex claim, Organizr's and Netdata's setup requests and the Duck DNS update no longer wait forever on a server that never answers: requests stop after 30 seconds (Organizr's setup 300), downloads once no data has come for a minute (wget: 30 seconds), so a slow but working download of a large archive is no longer cut off after 10 minutes. Some app tests still have no limit (#329). An existing Duck DNS install keeps its old update script until it is installed again (#329).
- The installs of Radarr, Sonarr, Lidarr, Prowlarr, Flood, NZBHydra, Medusa, SickChill, SickGear, Tautulli, calibre-web, SABnzbd, Jackett and Emby stop with an error when a download, clone, extraction or pip step fails, instead of reporting "installed" with a service that crash-loops. A failed clone names the folder an earlier failed attempt may have left in `/opt`, to delete before installing again. The rTorrent build stops when the libtorrent 0.15.3 resume fix does not apply, and a failed ratiocolor download says so. Boost goes to `/opt/boost_<version>` only once extracted and bootstrapped: a broken one was used by every later Deluge or qBittorrent build. If a build keeps failing on Boost, delete `/opt/boost_1_85_0` once (#327).
- `box` no longer waits forever on a Flood that does not answer during install, `box adduser` or `box chpasswd` (#329).
- `box install nginx`, `box update`, `box install letsencrypt`, `box install jellyfin` and `box install jfago` check the nginx config (`nginx -t`) before restarting or reloading it, and show nginx's error instead; Jellyfin and jfa-go now reload nginx instead of restarting it. Resilio Sync, Listenarr, Seerr, Superstation, Uptime Kuma, swizdash and Dispatcharr delete the server block they just wrote when nginx refuses it, and keep it, naming the other file, when the error is elsewhere; Listenarr, Superstation and Uptime Kuma move to 127.0.0.1 first, so a refused config no longer leaves them on every address. A broken config was restarted anyway, which stopped every app (#330).
- Netdata's nginx location only matches addresses that start with `/netdata/`: a downloads folder named netdata (under `/deluge.downloads/`, `/transmission.downloads/`) opened Netdata instead of the files. Existing server: `box upgrade nginx` (#331).
- `box upgrade` exits with an error ("Not upgraded: ...") when a named app has no upgrade script, like `box install` and `box remove`; the other apps named with it are still upgraded. `box upgrade --all` is unchanged (#340).
- The `debug <service>` command announced by `box update` exists for root: `/etc/profile.d/debug` was never loaded (no `.sh`). `box update` replaces it with `/etc/profile.d/swizzin-debug.sh`, which loads it for root only, from the next login. `debug_user`, which could not show swizzin's services, is removed (#340).
- The Transmission install, the Transmission, Deluge, rTorrent and NZBGet removals, the rTorrent update and upgrade steps and the Deluge and Transmission nginx scripts take swizzin's users instead of `/etc/htpasswd`, which can hold logins added by hand or miss a user (#340).
- A ruTorrent share link that finds nothing answers "File not found", followed by the file name when the shared file is gone, instead of an empty page. `box update` installs the corrected share plugin (#344).
- `box upgrade requestrr` stops, nothing changed, when it cannot copy Requestrr's settings before the swap; it went on, and a failed upgrade then put back an older copy from an earlier upgrade, or none. The copies are now named `<file>.<version>.bak`: the older `settings.json.bak`, `notifications.json.bak` and `approval_requests.json.bak` in `~/.config/requestrr` can be deleted by hand. (#345)
- The Sonarr, Radarr, Lidarr and Prowlarr installs give the app 2 minutes to answer at its first start, where Sonarr and Prowlarr gave 30 seconds, and when it does not answer they stop and disable it, then stop with an error. Radarr and Lidarr warned and went on: without the database that first start creates, the app got no login, and the install reported success with a service that was not running. Sonarr and Prowlarr stopped but left the app enabled: it started later with no lock, which `box remove` refuses, and without nginx no login until a visitor made one.
- A new Lidarr gets the same systemd unit as Sonarr, Radarr and Prowlarr: `KillMode=process` and a 20-second stop timeout, as in Servarr's own unit, and no `TMPDIR` in `~/.tmp`, a leftover of the Mono version. Its install reloads systemd before starting the unit, so a reinstall no longer starts the old unit, and installs curl, which it uses. An existing Lidarr keeps its unit and `~/.tmp` (delete that folder if nothing else uses it).
- Behind nginx, Prowlarr's `config.xml` names the master branch, the one its install downloads, when swizzin has to write the branch itself (a `config.xml` without one): it wrote develop, Prowlarr's test branch, which its built-in updater would then have followed. A branch set in Prowlarr's settings stays.
- Behind nginx, Radarr, Lidarr and Prowlarr give their API 15 minutes to answer, as Sonarr already did: an interactive search over many indexers, which the web page runs through the API, ended in a 504 error after nginx's default 60 seconds. Existing server: `box upgrade nginx`.
- nginx no longer turns on OCSP stapling nor asks a DNS resolver on 127.0.0.1, where nothing listens by default: Let's Encrypt certificates no longer carry an OCSP address, so stapling only logged warnings, and a user without the upstream of an app (`$remote_user.<app>`) waited 5 seconds for a 502 instead of getting it at once. Existing server: `box upgrade nginx` writes `snippets/ssl-params.conf` again (#331).
- `box deluser` deletes only the user's own upstreams in `/etc/nginx/conf.d` (now `swizzin-<user>.<app>.conf`). It deleted `conf.d/<user>.*` and `apps/<user>.*`, so deleting a user named like one of swizzin's files took that file from everyone: `shell` removed Shell In A Box's location, `dindex`, `rindex`, `qbtindex` or `tmsindex` a download listing, `swizzin` nginx's compression settings (#330).
- Behind nginx, Deluge, Flood and Transmission follow a user's new web port the next time their nginx script runs (`box adduser`, `box install` of the app, `box upgrade nginx`...), as qBittorrent already did. Their nginx scripts wrote a user's upstream only when it was missing, so after a port change nginx answered 502 until `box upgrade nginx`. A port that is not valid (a user's own Deluge or Transmission settings) keeps the previous upstream, with a warning, where `box upgrade nginx` deleted every upstream first (#330).
- swizdash keeps its port across `box remove nginx` and `box install nginx`, like the other apps on their own HTTPS port: it took 8444 again, or a new random port when 8444 was taken, so a dashboard moved off 8444 changed address. It still gets 8444 when first installed and the port is free (#330).
- The installs of Medusa, Nextcloud, nginx, NZBHydra and Tautulli, the builds of libtorrent, Deluge, qBittorrent and rTorrent, `box update` (nginx) and `box rtx` stop with an error when they cannot enter a folder they work in, instead of going on in another folder: unpacking, building or cloning there, or reading the PHP versions from the wrong place (#342).
- A password that contains `--test` no longer makes `box adduser` or `box chpasswd` run every app's test afterwards: only `--test` given as its own argument does. git errors from reading the installed version go to the log, not to the terminal (#340).
- `setup.sh rutorrent` or `swizdash` (on the command line or in `packages=` of `--env`) without nginx asks to install nginx, as the app picker already did: the check only read the picker's list, so they were installed without nginx. Under `--unattend` and `--env` setup asks nothing there: it installs nginx with them, and disables a running apache2 (`apache2=purge` in the env file removes it instead; a value other than `purge` or `disable` warns and disables it). The values of `PLEX_CLAIM` lines in the env file are masked in the log, like passwords and keys (#340).
- `box update` goes on when vsftpd cannot get the main site's certificate (it warns), and restarts vsftpd when it moves it to that certificate. A failed Node.js major upgrade (Debian's own `npm` conflicts with NodeSource's `nodejs`) now warns instead of stopping `box update` at every run, and a server whose `nodejs` was removed by hand no longer downloads the NodeSource key at each `box update`; installing a Node.js app there sets up the current NodeSource version again, as on a new server (#340).
- The nginx install and `box update` set PHP's `memory_limit` to 768M on its own line only, where they changed the first `128M` anywhere in `php.ini`; `box update` points only the PHP socket at the current PHP version, where it rewrote every `fastcgi_pass` line of a file that had one. After new requirements, `box update` restarts a running calibre-web, where it did only when its last log line was a restart request, and warns when pip fails (#340).
- Pressing Esc at a password or user name prompt of `setup.sh` (whiptail) stops it, as Cancel does, where it went on to generate a password. A password typed at the `box adduser` or `box chpasswd` prompt keeps its leading and trailing spaces, which were dropped. A user added from now on may also start, stop and restart their own Transmission, autobrr and qui with sudo, as for their other clients. An existing user gets the new rule with `bash -c '. /etc/swizzin/sources/globals.sh && _write_user_sudoers <user>'` as root. Without a terminal (`setup.sh --unattend` with no password or user name), setup says what is missing instead of only "Installation aborted!". The Nextcloud install and remove keep the spaces around the MySQL passwords typed at their prompts (#340).
- swizzin's apt functions (`apt_install`, `apt_remove`, `apt_update`, `apt_upgrade`, `apt_autoremove`) stop on apt's exit code. They searched the shared log for `E:`, which any line could contain (`NOTE:`), and without `uuidgen` the search started at the log's first empty line, so an error from an earlier run stopped every later install. `uuid-runtime` is no longer installed for it (#340).
- WireGuard gives a user with a uid from 2560 to 15535 a valid tunnel: their port went above 65535 from uid 10000, their address was not a valid one from uid 2560 (10.256.0.1), and uid 1000 and 10000 got the same one. Ports and addresses of uids below 2560 do not change, so existing client configs keep working; a uid outside 1000-15535 now gets an error instead of a broken tunnel. A user with a uid from 2560 to 15535 whose tunnel never started gets a new one, with new keys and a new client config in `~/.wireguard`: `systemctl disable --now wg-quick@wg<uid>`, then `/usr/local/bin/swizzin/install/wireguard.sh <user>` (#340).
- `box upgrade rtorrent` no longer runs `apt-get autoremove`, which removed every package left unneeded on the server, not only rTorrent's; `box remove rtorrent` still cleans up as every `box remove` does. The removes of Deluge, qBittorrent, Resilio Sync and x2go quote the package patterns they pass to apt, which the shell could turn into file names of the current folder (#340).
- Cancel or Esc in a plugin or theme list of `box rtx` goes back to the menu once. It went back, then on leaving that menu carried on with the cancelled list: it reset ruTorrent's permissions and opened the main menu again, so menus piled up (#340).
- `setdisk <user> max` removes the user's quota. It only printed the disk size and left a quota set before in place (#340).
- `box install plex` with a claim token waits up to a minute for Plex to write its settings, and writes the token while Plex is stopped, which could otherwise overwrite it. When the server cannot be claimed (no settings yet, or plex.tv refused the token, which is valid 4 minutes), the install says so: claim it at the first login. New Medusa installs have no `ExecStop` line that ran `kill -HUP` without a process number (#340).
- `box test` counts a port as open only when something listens on it (`ss`): `lsof` also matched an outgoing connection to that port. `box test nginx` fails when nothing listens on 443, where it only warned. `box test delugeweb` skips a user Deluge was never set up for, and fails when a deluge-web is stopped or not enabled, where it passed once every one was stopped (#341).
- `box test` checks that nginx asks for the site password: a request without a login must get nginx's 401, on every app behind it, under the main site (its API for Flood) and on their own HTTPS port (Resilio Sync, Listenarr, swizdash). An nginx config that lost its `auth_basic` left the app open to anyone while `box test` passed. Apps with a login of their own that nginx lets everyone reach (Emby, Jellyfin, Gotify, Kavita, Komga, Navidrome, FileBrowser Quantum, Requestrr, jfa-go, calibre-web, Tautulli, Ombi) and transfer.sh's downloads are not checked (#341).
- `box test transmission` checks that each user's Transmission refuses a request without a login, and another user's login (401), on its port, which every local account can reach. It only checked that its own user got in (#341).
- `box test` checks that Gotify, Kavita, Komga, Navidrome, FileBrowser Quantum and transfer.sh answer on their own port, with or without nginx. Without nginx, their test only checked that the service was active (#341).
- The temporary 2 GB swap file (`/.swapfile`) that the Deluge and qBittorrent builds add on a server with less than 4 GB of memory and swap is turned off and deleted also when the build fails: it stayed active until the next reboot, and the next build failed with "Does device have 2GB of free space?". A `/.swapfile` that already exists, the admin's own or one still active, is left alone, with a warning, where the build wrote over it. Boost's cleanup in `/opt` deletes only swizzin's own folders (`boost_<version>` and its build folder), where it deleted anything whose name contained "boost". A swap file left by an earlier failed build: `swapoff /.swapfile 2>/dev/null; rm -f /.swapfile` (#336).
- `box upgrade navidrome` and `box upgrade filebrowserquantum` go through the same swap as Sportarr and Uptime Kuma: the new release is prepared next to the current one, its database copied (`<file>.<version>.bak` next to it), and when the app was running and does not answer within 2 minutes, the previous release and its database are put back. Navidrome was unpacked over the running install, and FileBrowser Quantum's binary replaced, with no check that the new version started and no way back. Both say so and change nothing when the latest release is already installed; they record their version (`/opt/<app>/.swizzin-version`) from this upgrade on, so the next one still downloads once (#328).
- `box upgrade gotify` goes through the same swap as Navidrome: the new release is prepared next to the current one in `/opt/gotify.new`, `gotify.db` copied (`gotify.db.<version>.bak` next to it), and when Gotify was running and does not answer within 2 minutes, the previous release and its database are put back. It replaced the running binary with no check that it started and no way back. It also says so and changes nothing when the latest release is already installed, where it downloaded it and restarted Gotify at every run; it records its version (`/opt/gotify/.swizzin-version`) from this upgrade on, so the next one still downloads once. `box remove gotify` also deletes the folders a failed upgrade leaves (#366).
- `box upgrade kavita` checks that the new release answers within 5 minutes, else puts back the previous release and the copy of its database taken before the swap (`/opt/kavita/config/kavita.db.<version>.bak`); its covers and the rest of `config/` move between releases by renames, never copied. A new release that did not start stayed in place, with no way back. `box remove kavita` also deletes the folder such a failed upgrade can leave (`/opt/kavita.swizzin.*`) (#366).
- `box upgrade deluge` with `DELUGE_VERSION=2.2.x` set no longer shows a false "major version DOWNGRADE" warning, and no longer stops with an error when run without a terminal (dashboard, cron). The major-version warning is gone: every Deluge swizzin installs, built or from the repo, is 2.x (#334).
- `box install rutorrent` installs ruTorrent's latest GitHub release, the one `box upgrade rutorrent` reads, and stops when it cannot find it. It took the highest tag without "beta" in its name, so an rc or alpha tag could be installed, and install and upgrade could disagree (#334).
- The git clones and fetches of `box` and its scripts (ruTorrent and its plugins and theme, Medusa, SickChill, SickGear, Tautulli, Organizr, the Deluge and libtorrent sources, `box rtx`, `box update`) and the clone of `setup.sh` give up once less than 1 KB/s has come for a minute: a server that accepts the connection and then sends nothing kept them waiting forever. git no longer asks for a login when a repository went private or away, it fails instead. The ruTorrent theme and file manager clones are no longer cut off after one or two minutes when slow but working. pip, npm, Yarn and pnpm already had time limits of their own (#368).
- `box upgrade qbittorrent` from 5.3 to an older version (5.1, 5.2 or the distribution's package) moves each user's web UI settings back where that version reads them. qBittorrent 5.3 keeps them in a `[WebUI]` section that older versions ignore, so their web UI fell back to port 8080 on every address, without the user's password, and nginx and `box test` could not reach it. Upgrades that stay below 5.3 still restart each running qBittorrent.
- `box test qbittorrent`, `deluge`, `delugeweb`, `flood`, `autobrr`, `qui` and `transmission` check that each user's instance can be opened by that user only: the user's own login works on it, through the app's login API (they only checked that the page answered), a request without a login is refused (qBittorrent with `WebUI\LocalHostAuth=false`, or Flood with `--auth=none`, let any local account in), and the instance's own accounts (its config file or database) are that user's only, so no other user's login can open it (deluge-web has one password and no account name; deluged's `auth` file holds the user and `localclient`). `box test transmission` no longer sends another user's password to the user's Transmission, which a program of that user could have read. `box test qbittorrent` no longer queries qBittorrent with HTTP authentication, which it repeated for a minute after a start and qBittorrent 5.2 and later count as logins: with a wrong password, 127.0.0.1 (nginx's address too) was banned for an hour. `box test delugeweb` also works without nginx, where deluge-web serves HTTPS (#371).
- `box test` with no app name, and the tab completion of `box test`, take only the installed apps that have a test or an install script, and the completion of `box remove` only the installed apps that have a remove script: the first ran and offered stale locks of apps box no longer has (`dev`, `filebrowser`) through the generic test, which failed, the second every app box can install, installed or not, but not an app removed from box whose remove script is kept (#371).
- `box install jellyfin` waits until Jellyfin logs that its first start is complete (at most 3 minutes) before the restart that makes it read its certificate. The restart came about 3 seconds after the package started it: Jellyfin, still on its first start, ignored the stop, and systemd killed it 15 seconds later, while it might be writing its database. `box install emby` starts Emby instead of restarting it right after its package did, for nothing. Servers that already have them are not affected (#372).
- `box remove` keeps the data of Komga, Navidrome, Kavita, Gotify, Uptime Kuma, FileBrowser Quantum, the Calibre content server, Mylar, NZBHydra, SABnzbd, Jackett, Sportarr, Listenarr, Requestrr, Notifiarr, jfa-go, Tautulli, Medusa, SickChill, SickGear, The Lounge, Flood, Deluge, Bazarr, calibre-web, ZNC, NZBGet, autobrr, Netronome, qui, shinkro, qBittorrent, WireGuard, Tailscale, swizdash and ruTorrent unless the master answers yes to deleting it, as Sonarr or Plex already did; `<APP>_PURGE=yes` or `no` answers without a question, and without a terminal (the dashboard) it is kept. They deleted it straight away: a remove then reinstall meant to repair an app wiped its library, history, users or torrents. A new install uses the kept data again, and updates a kept Tautulli, Medusa, SickChill or SickGear checkout (`git pull --ff-only`, a warning when it fails); Mylar, SABnzbd, Sportarr and FileBrowser Quantum get a new config file, Jackett and Sportarr a new API key; autobrr, Netronome, qui, shinkro, Bazarr and calibre-web get the master's current password; Deluge and qBittorrent get new settings next to the kept torrents; WireGuard uses the kept keys again, so the users' client configs keep working; a kept Tailscale node is not logged out, stays in the tailnet's admin console and joins again as the same machine; ruTorrent's user profiles (settings and share links) wait in `/root/rutorrent-profiles.kept` with the share key, also when `box remove rtorrent` or `box remove nginx` removes ruTorrent, so old share links open again after a new install. `box remove nextcloud` and `box remove organizr` ask first and, answered no, remove nothing: `box remove` then says the app was kept, goes on with the other apps and exits 10, where it exited 0. Nextcloud cannot go without every user's files and its database, and Organizr's database, left under `/srv`, would be served by nginx (#324).
- `box remove seerr`, `superstation` and `dispatcharr`, answered yes to deleting the data, delete the master's folder as the master (`rm_as_user`), as the other remove scripts do, not as root: root never deletes in a folder a user can write to. Bazarr, Kavita, Medusa, SickChill, SickGear, Tautulli, jfa-go and The Lounge delete their `/opt` folder the same way: its content as its owner, then the empty folder (#324).
- Behind nginx, Sonarr, Radarr, Lidarr and Prowlarr keep their own settings in `config.xml`. When their nginx setup (`box install nginx`, or their install on a server with nginx) had to change one of the settings swizzin enforces (address, port, URL base, SSL, API key, login), it rebuilt the whole file from a fixed list: the instance name, the PostgreSQL settings and every other setting were lost. Only those settings are now replaced. A setting already lost stays so: set it again in the app.
- `box install nextcloud` looks for a MySQL or MariaDB server, not the `mysql` client: with only the client installed, it asked for the root password of a server that did not exist instead of installing MariaDB.
- Nextcloud's nginx config follows the current Nextcloud admin manual. JavaScript modules (`.mjs`), which current Nextcloud versions load, went to `index.php` without a JavaScript type, which browsers refuse for a module; the static file list, gzip types and asset headers are also the manual's. `box update` does not rewrite this config. Existing server: in `/etc/nginx/apps/nextcloud.conf`, inside `location ^~ /nextcloud`, add `include mime.types;` and `types { text/javascript mjs; }`, add `mjs` to the extensions of the `location` that lists `css|js`, then `nginx -t && systemctl reload nginx`.
- `box install nzbhydra` can run again after a failure: it unpacked into `/opt/nzbhydra2` directly and stopped on the folder an earlier attempt left. The release is now unpacked next to it, with the same steps as `box upgrade nzbhydra`, then replaces it.
- `box upgrade dispatcharr` (and its install) rebuilds the installed release when its Python environment no longer runs, which a distribution upgrade can cause, where it said the release was already installed and left Dispatcharr broken. The rebuilt release is started and checked, with the upgrade's database dump and rollback.
- `box remove x2go` purges xfce4 and pulseaudio only when its install added them and nothing else installed needs them, instead of every `xfce4*` package, a desktop the admin had before included; their dependencies go with the autoremove `box remove` runs. Installs from before this change recorded nothing: they keep xfce4 and pulseaudio, and the remove says how to purge them by hand (`apt purge xfce4 pulseaudio`, then `apt autoremove`).
- `box upgrade lounge` goes back to the previous release when the new one does not answer after its restart, or fails to install, instead of leaving The Lounge stopped. The Lounge now lives in `/opt/thelounge`, installed with npm as the `lounge` account and owned by root, instead of yarn global as root; `/usr/local/bin/thelounge` points to it. Existing installs move by themselves on their next `box upgrade lounge`: the current version is copied to `/opt/thelounge`, checked, then removed from yarn; if it does not answer from there, it stays on yarn global and the upgrade stops with an error. swizzin no longer installs yarn; the yarn an earlier install put in npm's global packages stays, for the admin to remove (`npm uninstall --global yarn`) if nothing else uses it.
- `box upgrade sabnzbd` installs the new release's Python dependencies before touching the current code, and puts back the previous code, venv, `sabnzbd.ini` and history database when pip fails or the new release does not answer after its restart. It deleted the current code first and restarted SABnzbd even when pip had failed.
- A rolled-back `box upgrade mylar` also puts back the venv as it was before the upgrade, where it kept the new release's requirements under the old code.
- `box upgrade emby` stops with an error on a server without Emby, instead of saying it is up to date.
- `box remove transmission` no longer runs `add-apt-repository` on Debian, where the Transmission PPA is never added.
- shinkro's session secret and encryption key always have their full length: about one install in a thousand got a shorter key. Existing installs: check that `encryptionKey` in `~/.config/shinkro/config.toml` has 64 hex characters; changing it makes shinkro unable to read the secrets it already stored.
- `box install plex` claims the server when Plex's `Preferences.xml` already holds an empty token, and reports a failure instead of "claimed" when it cannot write the token.
- `box upgrade deluge` keeps the remote daemons users added to their host list: it rewrote each user's `hostlist.conf` with the local daemon only.
- With the repo version of Deluge, the distribution's own `deluged` and `deluge-web` (web interface on every address, Deluge's default password) no longer run for a few seconds during the install: they are masked while apt installs them.
- `box remove deluge` and `box remove qbittorrent` delete the packages they built in `/root/dist`, and swizzin's boost in `/opt` once neither client is installed. The Deluge build no longer leaves `/root/user-config.jam`.
- Resilio Sync's apt repository is fetched over HTTPS. Existing installs: `sed -i 's|http://linux-packages.resilio.com|https://linux-packages.resilio.com|' /etc/apt/sources.list.d/btsync.list`
- qBittorrent, Deluge and libtorrent are built for any CPU of the server's architecture (no `-march`) instead of the server's own CPU (`-march=native`), which crashed once the server or its VM moved to another CPU. A native libtorrent is no longer offered for reuse. Existing installs: `box upgrade qbittorrent` and `box upgrade deluge`, choosing the same version, rebuild them.
- When apt stopped `box install quassel`, `quasselcore` stayed masked: the mask link is now removed when the install ends, and `box remove quassel` unmasks it.
- `box install transmission` no longer lets the package start its own `transmission-daemon` on its defaults for the seconds before swizzin disables it: the unit is masked while apt installs the package.
- `box adduser` and `box chpasswd` set the system password first and stop when a step fails, instead of announcing a success with the password files and the account out of step. A web login `box chpasswd` could not write ends it with a warning and a non-zero exit.
- The password strength check no longer accepts any password that contains "OK": it read the word anywhere in cracklib's answer, which starts with the password.
- `box update` runs every update script even when one fails, lists the failed ones and exits non-zero; `box upgrade` still upgrades the app. The ZNC certificate step only warns, as vsftpd's does: on a server where it found no certificate, it stopped every `box update` and `box upgrade`.
- Only one box command that changes the server runs at a time: two `box chpasswd` could lose one change of `/etc/htpasswd`, and a command during `box update` ran scripts being replaced. Another one says "Waiting for another box command to finish...", waits up to 30 minutes, then fails with a message. `status`, `logs`, `list`, `help` and `test` never wait.
- `box deluser` no longer kills the processes of other accounts that have the deleted user's home open, a root shell sitting there included.
- `setup.sh` checks the release and the architecture before changing anything on the server, instead of after running apt and cloning swizzin.
- `setup.sh` sets the open-files limit in `/etc/systemd/system.conf.d/swizzin-nofile.conf`, with its `[Manager]` section: the line it appended to `/etc/systemd/system.conf` was ignored when that file was missing. Existing servers: remove the `DefaultLimitNOFILE=500000` line setup appended to `/etc/systemd/system.conf`, run `printf '[Manager]\nDefaultLimitNOFILE=500000\n' > /etc/systemd/system.conf.d/swizzin-nofile.conf`, then `systemctl daemon-reexec`.
- No `tput` errors when box runs without a terminal type (cron, the dashboard): the colours are left out.
- The "Currently on branch: (unnamed branch)" notice, shown at every box command after the first `box update`, shows only when `/etc/swizzin` is not on `origin/master`.
- `/root/logs` is rotated by logrotate, installed by `box update` (weekly, 8 weeks kept); the file each `box test` leaves there is deleted after one to two weeks.
- `php-fpm-cli` and the `box test` scripts work when run by hand: they load box's functions themselves.
- Bazarr, Jackett, Gotify, Komga, Kavita, Mylar, Medusa, The Lounge, Dispatcharr, jfa-go, the Calibre content server, FileBrowser Quantum, NZBGet, Syncthing, Tautulli, SABnzbd, Notifiarr, qBittorrent, Transmission, Deluge and Resilio Sync (for the per-user apps, the master's instance) wrote their lock and said installed without checking that the app started, so `box` took a broken install for done. The install now waits for the app to answer, and when it does not, stops before the lock with an error naming `journalctl -u <unit>`: run `box install <app>` again once fixed.
- The nginx scripts of Navidrome, Komga and FileBrowser Quantum stop with an error, nginx untouched, when the app's config has no valid port, where they wrote an nginx config nginx refuses.

### Changed
- The theme of the download listings 1.3.4 (from 1.3.3; existing server: `box update`): zip files get the archive icon again, a file without extension (`bin`, `README`) the generic one instead of the archive or code icon, and flac, webp and nfo files their own; on an address with doubled slashes (`//user.downloads//sub/`), the breadcrumb links no longer lead to another site. The breadcrumbs now need a browser from 2018 or later.
- Listenarr 1.11.6 (from 1.11.2). Existing server: `box update`, then `box upgrade listenarr`.
- rTorrent and its libtorrent 0.16.31 replace 0.16.28 in the version menu (0.16.29 fixed security issues; 0.16.31 sends a single-file torrent to `directory.default`). ruTorrent's floor for rTorrent 0.16 is now 5.3.27, the first release using the `load.*_edited` commands 0.16.29 added to resume edited torrents: `box upgrade rtorrent` upgrades an older ruTorrent first. `RTORRENT_VERSION=0.16.28` and `0.16.30` are now refused: use 0.16.31. Existing server: `box update`, then `RTORRENT_VERSION=0.16.31 box upgrade rtorrent`.
- Without nginx, the installs of Bazarr, Jackett, Medusa, Mylar, Sonarr, Radarr, Lidarr, Prowlarr, Kavita, Komga, Transmission, NZBGet and Superstation warn that the app listens on every address over plain HTTP, where passwords cross the network unencrypted, as the other apps already did.
- `box test <app>` fails, saying the app has no test, for an installed app without a test script, where it ran a generic test that guessed a service named like the app, the port of its nginx conf and `/<app>` behind nginx. Every app has its own test now. The locks of apps box no longer has are still left out of `box test`.
- CI: GitHub Actions, pre-commit and its hooks are pinned to fixed commits; Python formatting is checked with ruff format, and Python types with mypy in strict mode (`mypy.ini`). shellcheck's optional `which` and "quote safe variables" checks now run in editors: their names were misspelled, so shellcheck skipped them.
- CI: shellcheck fails on every finding, info and style notes and the optional checks included, where it failed on warnings only, and array expansions must be quoted (SC2068 is no longer turned off). The scripts quote every variable that holds one value, so a user name or path with a space or a glob character stays one argument, and the lists that were split on spaces (apt packages and options, build options) are arrays.
- swizdash 0.1.35 (`box update`, then `box upgrade swizdash`): updates of the libraries its page is built with, nothing else.
- swizdash 0.1.34 (`box update`, then `box upgrade swizdash`), from a second audit of the dashboard's code: a disk whose SMART check fails is shown as failing, where it was "unknown", and the home page warns about it and about a degraded RAID array; a failed apt shows an error, not "up to date"; restarting nginx from the page checks its config first, where a broken one left nginx down; a removal that fails starts the app again; a page left open across a later update asks to be reloaded, where it went blank; the root helper limits what a user's torrent client can answer.
- swizdash 0.1.33 (`box update`, then `box upgrade swizdash`), from the dashboard's code audit: a software RAID array that could not be assembled is shown in red instead of "no RAID"; Stop and Restart ask first; a removal from the page backs up each folder as the account that owns it, so ZNC can be removed and root no longer reads an app account's folder; the root helper logs the calls that change something (`journalctl -t swizdash-helper _UID=0`) and checks SMART even when another account names a process after smartctl; any signed-in user can no longer start root processes as fast as they send requests (journal and service states are cached); copied diagnostics leave out the account and server names; the header search works with the keyboard.
- swizdash 0.1.32 (`box update`, then `box upgrade swizdash`): the Port column of the per-user apps (Deluge, Flood, qBittorrent, qui, autobrr, Transmission) reads the master's upstream file under its new `swizzin-` name (#393).
- swizdash 0.1.31 (`box update`, then `box upgrade swizdash`): calibre-web gets an Install button, now that its install needs no terminal (#369); Decluttarr, Dispatcharr, Maintainerr, Ombi, Prowlarr, Seerr, Sonarr, Superstation and transfer.sh get a Remove button, which keeps their data, and Organizr loses its, as its removal now asks for a confirmation (#324).
- `box test` checks that an app refuses a request without its login as `nobody`, an account with no rights, as another local account would be refused: the request on its own port (qBittorrent, Transmission, Flood, autobrr, qui, NZBGet, NZBHydra, Bazarr, the Calibre content server and the *arr apps) was made as root. `box test netronome`, `shinkro`, `uptimekuma`, `superstation` and `dispatcharr` also check it, on an API address of the app: they only checked that it answered (#383).
- Ombi installs from its GitHub release on every OS, as it already did on Debian 13: its apt repository's signing key is bound with SHA1 signatures, which apt's verifier refuses on Debian 13 and may refuse on Ubuntu 26.04, and a source apt cannot verify makes every later apt step of every app fail. `box upgrade ombi` puts the previous version and its databases (`/etc/Ombi/<file>.<version>.bak`) back when the new one does not answer within 2 minutes, and says so and changes nothing when the latest release is already installed. `box remove ombi`, when it deletes `/etc/Ombi`, also deletes the `ombi` system account (#333, #328).
- `box upgrade` of Sportarr, Requestrr, Notifiarr, Kavita, Komga, Superstation and Uptime Kuma says so and changes nothing when the latest release is already installed: they downloaded it again and restarted the app at every run, so the app went down at each `box upgrade --all`. Kavita and Komga still retry making the master their admin. Superstation records its version from this upgrade on: its next upgrade still downloads once. Maintainerr, Seerr, autobrr, Netronome, qui and shinkro, which already did it, now share the check (`release_up_to_date`), and so does transfer.sh, which recorded its version but never read it. After an upgrade that kept a new version that did not start (no copy of the data to go back with, the previous one left in `/opt/<app>.old`), the next `box upgrade` installs the latest release again instead of saying it is up to date; the error says how to go back to `/opt/<app>.old` by hand (#328).
- The upgrades of Sportarr and Requestrr go through the same swap as Listenarr, Uptime Kuma, Seerr and Maintainerr. Sportarr keeps its copies next to its files (`<file>.<version>.bak` in `~/.config/sportarr`): the old `~/.config/sportarr/swizzin-upgrade-backup` folder can be deleted by hand. When the new version does not start and there was no copy of the data (no `sportarr.db` or `settings.json` yet), they no longer put the previous version back, which would open data the new one may have written in its own format: the upgrade stops with an error and keeps it in `/opt/<app>.old`. For all of them, a previous version put back after a failed upgrade is checked again, and the error says when it does not answer either.
- `box upgrade nzbhydra` copies NZBHydra's database and `nzbhydra.yml` before the swap (`<file>.<version>.bak`, next to them in `~/.config/nzbhydra2`), and when NZBHydra was running checks that the new version answers within 3 minutes: otherwise the previous version and those files are put back. It used to install the new version with neither, and print "upgraded" even when it did not start.
- The download listings of Deluge, qBittorrent and Transmission (`/deluge.downloads`, `/qbittorrent.downloads`, `/transmission.downloads`) keep an address with a path after a `.php` file inside the listing, as ruTorrent's already did, instead of handing it to the server's PHP. Existing server: `box upgrade nginx` writes them again; it used to rewrite only the Deluge and ruTorrent ones.
- Installed without nginx, Lidarr answers at `http://<your server>:8686/`, like Sonarr, Radarr and Prowlarr at theirs, instead of `:8686/lidarr/`: its install no longer writes a starting `config.xml` and lets Lidarr write its own. An existing Lidarr keeps its address; behind nginx nothing changes (`/lidarr/`).
- Installed without nginx, The Lounge, Gotify, FileBrowser Quantum, Uptime Kuma, autobrr, qui, Netronome, shinkro, qBittorrent, Tautulli, SABnzbd and calibre-web end their install with a warning that they listen on every address over plain HTTP, so passwords cross the network unencrypted, and that `box install nginx` moves them behind HTTPS. Webmin and Shell In A Box warn that they listen on every address with a self-signed certificate, and that their login prompt takes the server's accounts outside of sshd's rules. Nothing else changes: without nginx they stay on every address, or nobody could reach them (#337).
- `box help` and the README show `box deluser` without a password, document `--dev` and `--test` (after install, remove, upgrade, update or adduser), and say that `box upgrade` runs `box update` first (git included: on a test copy of a branch, use `box upgrade --dev` or `/etc/swizzin/.dev.lock`). Tab completion of `box` also completes `test` (the installed packages), `upgrade --all`, `--dev`, and user names for `deluser`, `chpasswd` and `fix-downloads` (as root) (#343).
- vsftpd uses ports 32002-32101 for passive data connections (`pasv_min_port`, `pasv_max_port`), where it took any port, which no firewall rule could open ahead: above the apps' ports (10001-32001), below Plex (32400) and rTorrent's port blocks (33000 up). The fail2ban jail covers them too. A firewall in front of the server must let TCP 32002-32101 in, next to port 21. Existing server: `box remove vsftpd`, then `box install vsftpd`, or add both lines to `/etc/vsftpd.conf` and `systemctl restart vsftpd`.
- New The Lounge installs write a short `config.js` with only swizzin's settings (history, theme, real name, and the address lines the nginx script rewrites): The Lounge fills in its own defaults. Existing installs keep theirs, and its nginx script works with both.
- The Deluge and qBittorrent builds no longer look for, nor offer to fix, a shared libtorrent: every build swizzin makes is static. `LIBTORRENT_REBUILD` is no longer read; remove it from an unattended `.env`.
- Kavita's code in `/opt/kavita` belongs to root; only `config/` and `wwwroot/index.html` (where Kavita writes its base URL at each start) stay the master's, so Kavita can no longer rewrite its own program. Existing installs: the next `box upgrade kavita` applies it.
- The install and remove menus of a bare `box` go through `box install` and `box remove`, with their checks (the list of failures, the removal check, `apt autoremove`).
- Dropped the unused `tcl`, `tcl-dev` and `dirmngr` dependencies (gnupg still brings dirmngr), the permission flip of the bash completion file at every `box update`, and the QuickBox-era banner of `box install quota`, which now asks one question.
- `setup.sh` takes the master's password from `BOX_PASSWORD=<password> bash setup.sh …`, as `box adduser` does. `--pass` still works, with a warning: every account can read it in the process list during the install. The password is no longer printed back.
- `box --help` works, `box help` shows the `it` and `rm` short forms and the `rtx` subcommands, and `rtx help` prints its usage.
- `box chpasswd` no longer sets Superstation's password, which is now its own.
- `box upgrade komga` puts the new release in place through `release_swap`, like the other apps: the last version's database copies now stay next to them (`database.sqlite.<version>.bak` and `tasks.sqlite.<version>.bak` in `~/.config/komga`), where a successful upgrade deleted them; its task queue is now backed up and put back too.
- When a new release that does not start crash-loops until systemd stops retrying (units that restart with no delay, such as Komga's), the upgrade now starts the previous release it puts back: systemd refused that start and left the app stopped.
- Every nginx script writes its app's config through `nginx_app_conf`, which runs `nginx -t` and puts the previous config back (or writes none) when nginx refuses the new one, with an error: a bad config no longer waits for nginx's next restart to stop every app. When the refused file is another one, the new config is kept with a warning and the script goes on. The apps on their own HTTPS port (Resilio Sync, Dispatcharr, Listenarr, Seerr, Superstation, Uptime Kuma, swizdash) now get their previous server block back where a refused rewrite deleted it. Deluge, Emby, Jackett, Medusa, NZBHydra, qBittorrent, SABnzbd, Shell In A Box, SickChill, SickGear, Syncthing, Tautulli, Transmission and Webmin now write their config again at each run, like the others, where they kept an existing one; `box upgrade nginx` no longer deletes the configs before writing them (but ruTorrent's, which its script still writes only when missing). Existing servers: `box upgrade nginx` brings the current templates; a hand edit in one of these 14 configs is replaced, keep it in another file of `/etc/nginx/apps`.

### Removed
- The `box update` steps that retried making the master Navidrome's or Ombi's admin: their install now fails without it. One an earlier install left without an admin, after its warning, is fixed with `box remove <app>` then `box install <app>`, or by making the admin by hand through an SSH tunnel to its port.
- The `box update` steps that retried Emby's and Jellyfin's first-run wizard and NZBHydra's login: their install now fails without them. An app an earlier install left that way, after its warning, is fixed by hand: finish Emby's or Jellyfin's wizard through an SSH tunnel (`ssh -L 8096:127.0.0.1:8096 <user>@<your server>`, `8920` for Jellyfin), turn on NZBHydra's login in its Config > Authorization, or run `box remove <app>` then `box install <app>`.
- The `box update` steps for an Ombi installed from its apt repository (the move to its GitHub release on Debian 13, the fix of a half-configured Ombi 4.53 package), and the apt branches of `box upgrade ombi` and `box remove ombi`. An Ombi installed from apt on Debian 12 or Ubuntu by an earlier version is no longer handled by box: as root, `cp -a /etc/Ombi /root/Ombi-data`, `apt purge ombi`, `rm -f /etc/apt/sources.list.d/ombi.list /usr/share/keyrings/ombi-archive-keyring.gpg`, put `/root/Ombi-data` back as `/etc/Ombi` if the purge deleted it, then `box upgrade ombi` and `systemctl enable --now ombi` (#333).
- `box go brr`, a hidden joke command that installed mpv and autobrr while playing a video in the terminal. `box install autobrr` installs autobrr (#344).
- The Radarr install no longer ends with "Please adjust your Ombi / Tautulli / Bazarr setup accordingly": a leftover of the 2020 move from Radarr v2 to v3, which changed Radarr's address, it asked nothing a new install needs.
- qBittorrent 4.3 to 5.0 leave the version menu and `QBITTORRENT_VERSION`: 4.3 and 4.4 are very unlikely to build on the supported releases, and 4.5, 4.6 and 5.0 do not build against the Qt 6.10 of Ubuntu 26.04. The supported builds are 5.1 to 5.3 (all on Qt 6 and cmake); the Qt 5 and autotools build paths that only 4.3 used, and the security patch of 4.6.7 (`sources/patches/qbittorrent`), are gone. An unsupported `QBITTORRENT_VERSION` stops with the list of supported values (#334).
- Deluge 2.0 and 2.1 leave the version menu and `DELUGE_VERSION`: they import Python's `cgi` module, which Python 3.13 removed, so the deluged they built on Debian 13 and Ubuntu 26.04 could not start. The menu keeps "Repo" and "Deluge 2.2"; another `DELUGE_VERSION` stops with the supported values (#261).
- nginx settings that had no effect: the Diffie-Hellman parameters `box install nginx` generated, which took a while (the cipher list only takes ECDHE, which never uses them; an existing `/etc/nginx/ssl/dhparam.pem` is harmless and stays until `box upgrade nginx` drops its `ssl_dhparam` line), the port-80 `/.well-known` location pointing to a folder nothing creates (acme.sh answers its challenge from its own location), and the proxy cache lines without a cache. `box install letsencrypt` no longer refuses the `.cf`, `.ga`, `.gq`, `.ml` and `.tk` domains with Cloudflare: Freenom, which sold them, has closed.
- `setup.sh` no longer installs `lsb-release`: swizzin reads the release from `/etc/os-release`. Servers that have it keep it.

## [4.0.0] (Dec 12 2026)

### Removed
- The original swizzin web panel (`box install panel`) and everything it used: swizdash replaces it, now that every user logs in to swizdash and sees their own apps. Its install, upgrade, nginx, test, update and remove scripts are gone, with its sudo rules, the ACLs `box adduser` and `box chpasswd` gave its `swizzin` account, and its slot in `setup.sh`, which offers swizdash instead. A server that still has it: run `box remove panel` before the `box update` that brings this version.
- The one-time `box update` steps and other code that only moved, repaired or cleaned up after older installs: the fork's servers have no such install, or already ran them. A server that still has such an older install: remove the app and install it again. By app:
  - Tautulli: its move off pyenv and its login migration (`pyenv_remove`). calibre-web: its admin123 and venv-owner fixes and its kepubify move (`calibreweb_kepubify_path`, swizlogin's `calibreweb-kepubify`). x2go: the repository clean-up. File Browser: its warning and the rest of its scripts (remove, nginx and test scripts, `sources/functions/filebrowser`, its `box chpasswd` entry and its block in `box remove nginx`); `box install filebrowser` still points to FileBrowser Quantum.
  - The login steps of Sonarr, Radarr, Lidarr, Prowlarr (`servarr_login_ready`), Bazarr, the Calibre content server, Jackett, Medusa, SickChill, SickGear, Mylar, NZBGet (with its unit rewrite and `nzbget_drop_local_trust`), Quassel, Resilio Sync and Syncthing, and Flood's account step; the swizdb `<app>/login-migrated` keys they wrote are no longer read (NZBHydra's step stays: its install falls back on it). The *arr and Bazarr API and calendar location rewrite, Bazarr's config folder mode, and the `--enable-local-write` clean-up of the Calibre content server (its nginx script and `box remove nginx`).
  - autobrr's base URL move; the binary owner fix of autobrr, Netronome, qui, shinkro and Navidrome, with `rm_release_docs` (`box remove autobrr`, `netronome` and `qui`); shinkro's argon2 step.
  - The `10-swizzin-restart.conf` drop-ins `box update` added to the units of autobrr, Netronome, qui, Flood, Transmission, qBittorrent, the Calibre content server, calibre-web, SickGear, shinkro, jfa-go, Medusa, SickChill, Tautulli and Bazarr (their installs write these settings in the unit), and their clean-up in `remove_unit` and `box uninstall`; nginx keeps its own.
  - jfa-go's move to 127.0.0.1 and its old-setup warning; LibreSpeed's site password step and the git copy check of `box upgrade librespeed`; Netdata's updater unmask and 127.0.0.1 step; Nextcloud's never-set-up step and `libxml2-dev` in its removal; Jellyfin's private key group read; Deluge's `/etc/skel` clean-up (`deluge_skel_cleanup`); Duck DNS's `duck.sh` fixes and lock-less leftovers; Plex's plexupdate removal; the port record of Dispatcharr, Listenarr, Seerr, Superstation and Uptime Kuma in `box update`; the owner fix of `/opt/.venv` (its link warning stays).
  - Rapidleech and xmrig: their `box update` warnings and their remove, nginx and test scripts (`box install` still says why they are gone).
  - What an older removal left: the panel's unit and account and its sudo rules, which an older `box remove nginx` deleted (its nginx script wrote them again), ZNC's unit and certificate hook line, vsftpd's certificate hook line. What older installs left, in the removals: Emby's 2019 apt list, Jackett's init script, `quasselcore.BAK`, ZNC's backports pin, Webmin's `webmin.list.save` and `trusted.gpg.d` key (also in its install), WireGuard's root-owned folders, Plex's upstart file, rclone's `user_allow_other` warning and `.warned` marker; in the upgrades: Calibre's libopengl0, The Lounge's yarn, the panel's old git remote.
  - Also: the removal of the `/usr/local` curl and c-ares (`sources/functions/curl`, also run by rTorrent's install and upgrade), of the `/<user>` XMLRPC locations, of `http2_push_preload` and of the swizzin-built xmlrpc-c (`remove_xmlrpc_c`); the restart settings added to existing nginx and rTorrent units; the preload and `close_low_diskspace` lines added to existing `.rtorrent.rc`; ruTorrent's `$XMLRPCMountPoint` fix and geoip2 switch; swizdash's unit hardening, nginx request limit and iproute2 step; the `/.swapfile` mode fix.
- `box install filebrowser` and `box upgrade filebrowser` (#275): File Browser (filebrowser/filebrowser) is archived upstream and gets no more security fixes, and two of its flaws (command execution, sessions that cannot be revoked) will not be fixed. `box install filebrowser` now points to FileBrowser Quantum.
- `box remove airsonic` and the rest of Airsonic's scripts (its nginx conf writer, its Java 8 update step and `sources/functions/java`), earlier than the two years swizzin usually keeps a removed app's remover (#243). Its install was removed on 2026-11-27. A server that still has Airsonic keeps running it; to take it away by hand: `systemctl disable --now airsonic`, `deluser --system airsonic`, `rm -rf /opt/airsonic /etc/systemd/system/airsonic.service /etc/nginx/apps/airsonic.conf /install/.airsonic.lock`, `systemctl daemon-reload`, `systemctl reload nginx`, `apt purge` the Java 8 package if nothing else needs it (`temurin-8-jdk` on Debian, `openjdk-8-jre` on Ubuntu), then `rm -f /etc/apt/sources.list.d/adoptopenjdk.list /usr/share/keyrings/adoptopenjdk-archive-keyring.gpg`, and also `/etc/apt/sources.list.d/temurin.list /usr/share/keyrings/temurin-archive-keyring.gpg` once no `temurin-*` package is left. Until then, `box remove nginx` followed by `box install nginx` drops Airsonic's `/airsonic/` address: no script writes its nginx config any more.
- The `/<user>` rTorrent XMLRPC location (`/etc/nginx/apps/<user>.scgi.conf`): nginx and every PHP app share the www-data account, so any of them could run commands as each rTorrent user. Point external clients (Sonarr, Radarr, autobrr, Transdroid, nzb360) to `https://<host>/rutorrent/plugins/httprpc/action.php` instead, which needs ruTorrent. www-data keeps the rTorrent socket only while ruTorrent still runs in its PHP pool.
- The curl and c-ares built from source into `/usr/local` for rTorrent, and `box upgrade curl`. That build replaced libcurl for every program (PHP, Transmission, `/usr/bin/curl`) and got no security fixes; rTorrent 0.15.3 and later resolve UDP trackers and DHT themselves (UDNS) and the distribution's libcurl resolves HTTP trackers without blocking.
- armhf (32-bit ARM, such as Raspbian on an older Raspberry Pi): swizzin supports amd64 and arm64 only. Setup now stops on any other installed system architecture (a 64-bit kernel under a 32-bit Raspberry Pi OS counts as armhf) with an error naming the two supported ones, where it used to warn and ask. On an armhf server already installed, the apps keep running and `box update` still works, but `box install` refuses autobrr, FileBrowser, FileBrowser Quantum, Gotify, Jackett, Kavita, Lidarr, Navidrome, Netronome, Notifiarr, Ombi (where it comes from GitHub releases, Debian 13), Prowlarr, qui, Radarr, Requestrr, shinkro, Sonarr and transfer.sh with an error naming the architecture, and so does `box upgrade` of those that have one; Bazarr installs its extra build libraries on arm64 only, without libatlas-base-dev (numpy ships ready-built for arm64). A Debian 13 armhf server with Ombi from apt keeps that apt package, which no longer gets updates: `box update` warns at each run that it stays on it. Move to an arm64 OS (Raspberry Pi 3 and later run one) to keep installing and upgrading them.
- `/install/.libtorrent.lock`, which no install writes since the Deluge builds of 2020, and its empty test (#240).
- Options, names and branches nothing uses any more: the `--skip-checks` option of the apt helpers (no script passed it: the dpkg lock check, `apt-get check` and the `--simulate` run always happen), the `RADARR_OWNER` alias `radarrOwner`, the `Type=simple` fallback for systemd older than 240 in the autobrr, Navidrome, Netronome, qBittorrent, qui and shinkro units (Debian 12 has systemd 252: they all get `Type=exec`, as before), the Python 2 `python-libtorrent` binding and the `qtbase5-swizzin`, `qttools5-swizzin` and `cmake-swizzin` packages in the Deluge and qBittorrent scripts, the `libicu6*` build dependency of qBittorrent and `wireguard-dkms` in `box remove wireguard` (no supported release has them), `git-core` and `libncurses5-dev`, replaced by the real packages `git` and `libncurses-dev`, a per-user stub in the Calibre content server install, and unread variables (`setup.sh --local`, which still works, Plex's claim, Organizr's user list, six terminal colours). `unattended.example.env` and the test matrix now list `DISPATCHARR_PURGE`, `SEERR_PURGE` and `SUPERSTATION_PURGE`.
- `box remove autodl`, `box remove mango`, `box remove pyload` and `box remove readarr`, with the rest of their scripts and the `box update` warnings about them: Readarr's nginx conf writer and test, its place in Decluttarr's apps, in `box remove nginx` and in the *arr API location fix; autodl's irssi service in `box deluser`, in the sudo rule of new users and in the configs `box update` closes in the homes. Every server running this fork was set up from December 2026, when none of these could be installed any more. `box remove <app>` now tells the admin to remove them by hand.
- The `box update` steps for states no server set up from December 2026 has: the apt keyrings older installs left empty; Calibre's libxcb-cursor0; Emby's websocket headers; htpasswd mode, `/root/*.info` mode, home mode, log password scrubbing, quota and panel sudoers, sudoers aliases and modes, rclone `user_allow_other` warning, Shell in a Box restriction, sickgear template, Sonarr nginx, `%I` units, compiled unrar, WireGuard `/etc/sysctl.conf` line, libtorrent lock steps; the www-data group to ACL migration and its `disable_symlinks` rewrite (`/install/.www-data-acl.done` is no longer written); the media servers' group message and Jellyfin's certificate ACL; the Transmission and qBittorrent config restores and listen-address moves, Deluge's listen-address move; calibre-web's pip upgrade and nginx buffer; Mylar's setuptools; nginx's fancyindex link, download-listing rewrites, body size, ciphers, gzip and leftover listings; Plex's old list; rTorrent's `KillMode=none` and `chmod 777` edits; ruTorrent's club-QuickBox default, profile deny rule, media plugin 1.1 and quota plugin fixes; Syncthing's move to its v2 channel (also in `box upgrade syncthing`); xmrig's `KillMode`; the panel's `acl` step in its upgrade. Also the Sonarr v3 mono clean-up in `box remove sonarr`, the `/etc/sysctl.conf` and unstable repository clean-ups in `box remove wireguard`, the check for other venvs on pyenv in `box remove tautulli`, and the armhf branch of the unrar install.
- `box rtx` no longer offers the `pausewebui` plugin nor the Agent34, Agent46, FlatUI_Dark, FlatUI_Light and FlatUI_Material themes (#282): unmaintained, they do not work on ruTorrent 5 (pausewebui's pause and refresh buttons do nothing; the themes break the toolbar and leave parts of the page unstyled). `box rtx install-plugin` and `install-theme` refuse them with that reason. A server that installed them keeps them: `box rtx remove-plugin pausewebui` and `box rtx remove-theme <theme>` still remove them.

### New
- `box uninstall` removes every installed app (most removals ask before deleting the app's data, as `box remove` does; The Lounge, NZBGet, Tailscale and swizdash delete theirs without asking), then nginx once every other app is gone, then swizzin itself: `/etc/swizzin` (with its local changes, when it is a checkout with `.dev.lock`: a warning says so; a link made by `setup.sh --local` goes, the checkout stays), the `box` command, its completion and the `debug` shell function, `/install`, `/root/logs`, swizdb (`/var/lib/swizzin`), the web passwords (`/etc/htpasswd` and `/etc/htpasswd.d`), the password files in `/root` (`/root/.master.info` included), swizzin's sudo rules (the `secure_path` and `env_keep` files and each user's own, also of an account deleted by hand), the BBR sysctl file, the `DefaultLimitNOFILE` line of `/etc/systemd/system.conf`, the www-data ACLs on the homes and download folders, each user's `/etc/tmpfiles.d/<user>.conf`, a `/.swapfile` left by an interrupted build (unless fstab or a swap unit uses it), the stray `libtorrent` and `delugeweb` locks, and the PATH line of `/root/.bashrc`. acme.sh (`box install letsencrypt`) stops renewing the certificates it put in `/etc/nginx/ssl`, and is removed (its cron job and saved Cloudflare key with it) when it renews nothing else. It keeps the users, their homes and files (the master stays in the `sudo` group), `/root/dist` (the packages swizzin built) and the packages and apt components swizzin installs for itself, which the server may have had before: it lists them at the end, with NodeSource's Node.js when an app added it. When a removal fails, it stops before nginx and swizzin are removed, so no app is opened to the network and `box remove` still works; run `box uninstall` again once fixed. It needs a terminal, refuses to run from a web terminal (Shell In A Box, Webmin), which its removal would close, and asks for confirmation first. BBR and the raised open file limit stay in effect until the next reboot (#269).
- `box deluser` can be confirmed without a terminal (cron, `ssh` without `-t`): `DELUSER_CONFIRM=<user> box deluser <user>`. The variable takes the name of the user to delete, not `yes`, so a value left over in a script cannot delete another account: a different name stops with nothing deleted. Without it, the question stays, and without a terminal it still answers no (#256).
- Decluttarr (`box install decluttarr`), which watches the download queues of the Sonarr, Radarr, Lidarr and Sportarr swizzin installed, and removes the downloads that fail or stall, so the *arr app grabs another release. Installed without Docker, from its latest tag (upstream publishes tags, no release): the source and a Python venv with upstream's `docker/requirements.txt` (about 90 MB) in `/opt/decluttarr/<tag>.<random>`, `/opt/decluttarr/current` pointing to the one running. It runs as the master (`decluttarr.service`), in `~/.config/decluttarr` (mode 700): Decluttarr reads `config/config.yaml` and writes `logs/logs.txt` relative to its working folder, so its config is `~/.config/decluttarr/config/config.yaml`, written at install with the URL and API key of each of those apps (read from their `config.xml`, never on a command line) and kept by a new install after `box remove` and by upgrades. Install one of those apps first: the install refuses, before downloading anything, when it cannot read one, and does not add the apps installed after it (add them to `instances` in the config). Decluttarr deletes downloads and their files from your download client, so it starts on its safest settings: **test run** (`test_run: true`), where it only logs what it would remove (`Job '...' triggered removal: <title>` in `journalctl -u decluttarr`) and removes nothing. Set `test_run: false` once the logs show it picks the right downloads, then `systemctl restart decluttarr`. Only the jobs that remove downloads which cannot finish are on: failed downloads, and downloads stalled or stuck fetching metadata 3 checks in a row, 10 minutes apart. Off, listed commented in the config: failed imports, missing files, orphans, slow and unmonitored downloads (they also remove completed or seeding torrents, which hurts your ratio and can mean a hit-and-run on a private tracker, or only slow ones) and the searches (they load your indexers). No qBittorrent is set up: without it, Decluttarr cannot tell private trackers apart (`private_tracker_handling`) nor spare the torrents tagged `Keep` (`protected_tag`), and its file and seeding jobs do not run. No web page, so no nginx conf and no `box chpasswd`; one instance for the server, so no `box adduser`/`deluser`. About 30 MB of memory idle. `box upgrade decluttarr` builds the latest tag next to the running one, checks as the master that its Python packages load (else keeps the current build), switches to it, and switches back if Decluttarr does not keep running 40 seconds; it rebuilds the same tag when the venv no longer runs (a distribution upgrade changed Python), keeps `config.yaml`, and names the settings the new example config added. `box test decluttarr` checks its service. `box remove decluttarr` asks before deleting its config and logs (`DECLUTTARR_PURGE=yes` or `no` answers without a question); python3-venv stays.
- Dispatcharr (`box install dispatcharr`), an IPTV stream and EPG manager: it merges IPTV lists and TV guides and serves them to players as M3U, EPG, HDHomeRun or Xtream Codes. Installed without Docker, from its latest release: a Python venv in `/opt/dispatcharr/<version>`, its own Redis (with a password, on 127.0.0.1) and a PostgreSQL database `dispatcharr` reached through the socket as the master's role, without a password; data in `~/.config/dispatcharr`, mounted on `/data` for its services only. It needs nginx, and has its own HTTPS port without the site password: players cannot answer it, and Dispatcharr has its own login. The admin is the master with the master password, kept in sync by `box chpasswd`; the setup page never opens. `box chpasswd` leaves Dispatcharr's open sessions and API keys valid: revoke them in its settings. A Dispatcharr admin can run code as the master (plugins, connect scripts). Its M3U, EPG and HDHomeRun links (`/output/m3u`, `/output/epg`, `/hdhr/...`) need no login from local networks, and every account on the server and every PHP app of nginx's www-data counts as local; a stream link (`/proxy/ts/stream/<id>`) works from anywhere once known. A local account can also reach Dispatcharr's port directly and send a made-up client address, which gets around its login attempt limit and its address rules. On a shared server, remove the local networks from M3U / EPG in Dispatcharr's Network Access settings, and give players per-user Xtream Codes links. Without the PyTorch EPG matching (about 1 GB): Dispatcharr matches channels to guides by name only. About 490 MB of memory when idle, PostgreSQL and Redis included: one uWSGI worker, and one Celery worker that runs every queue and the scheduler on 8 threads, where upstream runs several processes; in this layout a refresh has no time limit, and recordings share these threads. Logs: `journalctl -u dispatcharr`. The install and each upgrade build the release on the server: about 1.5 GB of free memory and 2 GB of free disk, with a warning below that. It may add the NodeSource repository for Node.js, and the build tools (build-essential, python3-dev) stay after `box remove dispatcharr`. `box upgrade dispatcharr` dumps the database first and puts the previous release and the dump back if the new one does not start.
- Listenarr (`box install listenarr`), an audiobook manager like Sonarr: it searches indexers, sends the downloads to your torrent or Usenet client and organizes the books with Audible metadata. Upstream publishes canary prereleases only and calls it beta software: box installs the build pinned in `sources/functions/listenarr` (checked against its SHA-256), and `box upgrade listenarr` installs a newer pin after `box update`, keeping a copy of the database and putting the previous version back if the new one does not start. amd64 only: upstream builds no arm64 Linux release. It cannot run under `/listenarr/`, so nginx serves it on its own HTTPS port (shown at the end of the install), behind the site password, and its API (`/api/`) with its API key (Settings) instead, for Prowlarr and other apps. Its own login is on as well, from the first start, with the master's name and password (kept in sync by `box chpasswd`): Listenarr turns it off when its `config.json` is missing or damaged, and `box test listenarr` fails when it is off. Without nginx it listens on every address with its own login only. Installs libicu. Its Discord bot (`tools/discord-bot`, Node.js) is not set up. Data in `~/.config/listenarr` of the master. About 150 MB in `/opt/listenarr`, about 210 MB of RAM idle.
- Maintainerr (`box install maintainerr`), which cleans your Plex, Jellyfin and Emby libraries: rules find unwatched or old movies and series, show them in a "leaving soon" collection of your media server, then remove them through Sonarr and Radarr (and clear their Seerr requests). Upstream publishes Docker images only, so box builds its latest release on the server, without Docker: Yarn (the version the release ships) and Node.js 26 from NodeSource, the same Node.js swizdash uses, plus build-essential to compile its SQLite module. amd64 and arm64. The build in `/opt/maintainerr` (about 370 MB) belongs to root; it runs as the master, unit `maintainerr`, with its database, rules and logs in `~/.config/maintainerr` (mode 700). Maintainerr has no login of its own: it needs nginx, which serves it under `/maintainerr/` behind the site password, its API included. It listens on no port but on a socket, `/run/maintainerr/http.sock`, which only the master and nginx can open: the other accounts of the server cannot reach it, nor the Plex, Sonarr and Radarr keys entered in it. `box chpasswd` has nothing to change in it; the site password follows the master's as for every app. `box remove nginx` leaves it on its socket, unreachable, with a warning. Its anonymous weekly usage report is off (`TELEMETRY=off`). Its leftover-folder cleanup cannot delete folders under `/home`, which the service sees read-only. About 150 to 180 MB of memory when idle. The install and each upgrade build on the server: about 2.5 GB of free memory for a minute or two and 2.5 GB free in `/opt`, with a warning below that; when memory runs out, the kernel may kill another process instead, a download client or Plex. `box upgrade maintainerr` builds only a newer release, backs up the database next to it (`maintainerr.sqlite.<old version>.bak`), and puts the previous version and that copy back if the new one does not answer. `box remove maintainerr` asks before deleting `~/.config/maintainerr` (`MAINTAINERR_PURGE=yes` or `no` answers); build-essential, python3 and the NodeSource Node.js stay.
- Notifiarr (`box install notifiarr`), the notifiarr.com client that sends Sonarr, Radarr, Lidarr, Prowlarr, Plex and download client notifications to Discord: the release binary in `/opt/notifiarr`, checked against the release's checksums, run as the master with its config in `~/.config/notifiarr/notifiarr.conf`. Its web UI is on `/notifiarr/` behind the site password, then its own login: the master's name and password, kept in sync by `box chpasswd`. The notifiarr.com API key is required, from `NOTIFIARR_API_KEY` or a question: without one, Notifiarr's UI lets anyone who reaches its port, a local account included, set their own key or shut it down without logging in. Without nginx it is on its own port, `http://<your server>:<port>/notifiarr/`. The Sonarr, Radarr, Lidarr and Prowlarr swizzin installed are added to its config with their API key. `box upgrade notifiarr` installs the latest release and puts the previous one back if it does not start.
- Requestrr (`box install requestrr`), the maintained fork by thomst08: a Discord bot that lets your Discord server's members request movies, series and music, sent to Sonarr, Radarr, Lidarr, Overseerr or Ombi. Its self-contained .NET release runs in `/opt/requestrr` as the master, with its settings in `~/.config/requestrr`, under `/requestrr/` behind nginx (127.0.0.1 only) or on its own port without nginx. The master is its admin, with the master password, from the install on, so its registration page never opens; `box chpasswd` changes that password and logs its sessions out. Enter the Discord bot token and connect the apps in its settings afterwards. Never tick its "Disable web portal authentication" setting: nginx asks no password for `/requestrr/`, so its own login is the only one (`box test requestrr` warns). `box upgrade requestrr` puts the previous version and its settings back when the new one does not start, if Requestrr was running.
- Seerr (`box install seerr`), the successor of Overseerr and Jellyseerr: your Plex, Jellyfin and Emby users discover and request movies and series, which Seerr sends to Sonarr and Radarr. Upstream publishes Docker images only, so box builds its latest release on the server, without Docker: pnpm (the version the release pins, run through npx) and Node.js from NodeSource, the same Node.js swizdash uses (Seerr asks for Node.js 22 and runs on the newer one). amd64 and arm64 only: Next.js has no armhf build. The build in `/opt/seerr` (about 1.1 GB) belongs to root; it runs as the master, on 127.0.0.1 only, unit `seerr`, with its users, requests and settings in `~/.config/seerr`. It needs nginx: it cannot run under `/seerr/`, so nginx serves it on its own HTTPS port, shown at the end of the install. Until its setup is done (a media server chosen), Seerr makes admin whoever signs in first, even with a Jellyfin server of their own. The site password stays in front of its HTTPS port until then, but every account on the server can reach Seerr directly on 127.0.0.1 and make itself admin: finish the setup right after the install, on a shared server especially. Finish it with your Plex, Jellyfin or Emby admin account; within two minutes `seerr-setup.timer` sees it, drops the site password and stops. From then on Seerr's own login only, for its users and for apps calling its API with its key (Requestrr, mobile apps). By default every user of your media server can sign in and request: turn off "Enable New Jellyfin/Emby/Plex Sign-In" in Seerr's user settings to import users yourself. `box chpasswd` has nothing to change in Seerr, which has no swizzin account; until the setup the site password follows the master's as for every app. Seerr trusts nginx's address and HTTPS headers, so its session cookie is HTTPS only. Without nginx it stays on 127.0.0.1 with a warning: its setup page and Plex tokens would be open on plain HTTP. About 180 MB of memory when idle. The install and each upgrade build on the server: about 2.5 GB of free memory for a minute or two and 3 GB free in `/opt`, with a warning below that. When memory runs out during the build, the kernel may kill another process instead, a download client or Plex: at the install and at every `box upgrade seerr`, `box upgrade --all` included. `box upgrade seerr` builds only a newer release, backs up the database and `settings.json` next to them (`*.<old version>.bak`), and puts the previous version and that copy back if the new one does not answer. `box remove seerr` asks before deleting `~/.config/seerr` (`SEERR_PURGE=yes` or `no` answers).
- Sportarr (`box install sportarr`), the *arr for sports events (leagues, teams, fights, races), with torrents, usenet and IPTV recordings: its self-contained .NET release in `/opt/sportarr` (amd64 and arm64, no armhf build), its data in `~/.config/sportarr` of the master, on a random port. Behind nginx it is on `/sportarr/` with the site password, and Sportarr itself checks the same login (the master's, which `box chpasswd` keeps in sync). API clients (Prowlarr, download clients, calendar apps with `/sportarr/api/calendar.ics`) use `/sportarr/api/` with its API key and no site password, except the paths Sportarr serves without its key (IPTV streams and stream proxy, media server agents, league images), which keep the site password: point the Plex, Jellyfin or Emby agents of a media server on the same machine at `http://127.0.0.1:<port>/sportarr` (the port is in `~/.config/sportarr/config.xml`). Without nginx (or after `box remove nginx`) Sportarr is on its own port in plain HTTP: its pages ask for the master's login, sent unencrypted, and those keyless paths are open to anyone, IPTV source addresses included; install nginx before adding IPTV sources. Sportarr does not start when `config.xml` has no Basic or Forms login, which would leave it open to everyone. `box upgrade sportarr` installs the latest release, backs up the database first and puts the previous version back if the new one does not start; Sportarr's own update page only shows the new releases. Its anonymous usage data is off. ffmpeg (`box install ffmpeg`) is needed to inspect media files and to record.
- Tailscale (`box install tailscale`), a mesh VPN built on WireGuard: once the server joins your tailnet, your devices reach it and its apps without opening a port. Installed from Tailscale's own apt repository (pkgs.tailscale.com, Debian 12/13 and Ubuntu 24.04/26.04, amd64 and arm64), so apt updates it: no `box upgrade tailscale`. Safest defaults: Tailscale SSH off, no exit node, no advertised routes, and `--accept-dns=false`, so the server's own DNS (`/etc/resolv.conf`) stays as it is; no `tailscale serve`, so only what already listens on the server's addresses (the nginx site, apps on their own port) is reachable over the tailnet, and apps on 127.0.0.1 are not. To join without a browser, give an auth key from the admin console in `TAILSCALE_AUTHKEY`: box passes it to `tailscale up` through a root-only temporary file deleted right after, never on the command line, which every local account can read; `--reset` also turns off SSH, exit node and routes an earlier Tailscale state in `/var/lib/tailscale` may have. A key that does not join within 60 seconds (refused key, or device approval pending) gives a warning, and the install still ends with Tailscale installed. Without the key, box does not start a login: a pending login link is readable by every local account (`tailscale status`), and whoever opens it first adds the server to their own tailnet. The install ends by asking you to run `tailscale up --reset --accept-dns=false` over SSH as root and open the link it prints, so an install from the dashboard without the key needs SSH to finish. A server already logged in, even with Tailscale down, is left as it is, settings included. `box test tailscale` checks `tailscaled` and that the server is logged in and up. `box remove tailscale` starts `tailscaled` if needed and logs the server out (it leaves your admin console; if that fails, remove the device there yourself), then purges the package, its apt source and keyring, and `/var/lib/tailscale`. No web page, so no nginx conf; no `box chpasswd` (no swizzin password, the login is your Tailscale account) and no `box adduser`/`deluser` (one node per server).

### Changed
- Resilio Sync goes behind nginx when nginx is installed: nginx answers on its usual port, `https://<your server>:8888/gui/`, with the site's certificate (Let's Encrypt when installed) instead of Resilio's self-signed one, and the master's site password, which is also Resilio's login: one prompt. Its web UI moves to 127.0.0.1. `box remove nginx` puts it back on the server's address, port 8888, with its self-signed certificate. A server that already has Resilio Sync gets it at `box upgrade nginx` (or `box install letsencrypt`); if Resilio then asks for a password twice or refuses the master's, run `box chpasswd <master>`, which sets its login to the master's.
- Fewer apps serve users other than the master (#311). They are now **master only**: one instance, with the master's login, behind the master's site password (Calibre-Web: its `admin` account only, no site password, for Kobo readers; The Lounge still runs as its `lounge` account). Sonarr, Radarr, Lidarr, Prowlarr, Mylar, Calibre, the Calibre content server and Calibre-Web no longer take an owner at install (`<APP>_OWNER`, `mylar_owner`, `CALIBRE_LIBRARY_USER` and their swizdb keys are gone) and run as the master, and the Calibre content server asks for the master's site password instead of every user's. Netronome, shinkro and NZBGet run as `netronome@<master>`, `shinkro@<master>` and `nzbget@<master>` only (NZBGet as SABnzbd: the Usenet indexers and the *arr apps that feed it are the master's), the `rclone@<master>` mount is the only one (the `rclone` binary stays usable by every user), The Lounge has the master's account only and its `/irc/` page asks for the master's site password, and Organizr makes no account for the other users and keeps the master's site password in front, its API included (`box update` no longer takes it away once its setup is done). `box adduser`, `box deluser` and `box chpasswd` no longer touch these apps for other users.
  - A server that already has these apps is not converted. Their site password changes only when nginx's config is written again: `box upgrade nginx`, or for one app `. /etc/swizzin/sources/globals.sh; bash /usr/local/bin/swizzin/nginx/<app>.sh && nginx -t && systemctl reload nginx`. Until then The Lounge's `/irc/` has no site password, the Calibre content server takes every user's, Organizr none once set up, and Netronome, shinkro and NZBGet send each user to their own instance.
  - Before `box deluser <user>`, remove that user's Lounge account (`thelounge remove <user>` as the `lounge` account) and Organizr account (Organizr's user page), which `box deluser` no longer deletes; disable their Netronome, shinkro, NZBGet and rclone instances (`systemctl disable --now <app>@<user>`).
  - An app installed for another owner (Sonarr, Radarr, Lidarr, Prowlarr, Mylar, the Calibre library): before any other `box` command on it, `box remove <app>`, copy the owner's data from `/home/<owner>/.config/<App>` (or the library) into the master's home, then `box install <app>`. Do not run `box deluser <owner>` before that: it no longer refuses, and the app would run as the next account of that name.
- swizdash: every swizzin user logs in with their own password, from swizdash 0.1.27 (`box update`, then `box upgrade swizdash`). The master keeps the whole dashboard. Another user sees and controls only the apps that run under their name, their torrents and quota, and the server's load. nginx passes the name it checked, which swizdash trusts only with its token. An older swizdash still lets only the master in, even when `box install letsencrypt` or `box install nginx` writes its nginx config again.
- Prowlarr logs at the Info level, as Sonarr, Radarr and Lidarr do, no longer Debug: it left alpha with its 1.0. Existing installs keep their level until `box install nginx` writes its config again, or change it in Prowlarr's Settings > General.
- `setup.sh`'s final message gives swizdash's address when it is installed. The README explains which web interface is for whom.
- `box upgrade --all` answers a yes/no question of an upgrade script with its default, also in a terminal, and counts an app whose question has no default as failed. No upgrade it runs asks one today: this keeps a future question from stopping the run. The apps that ask (Deluge, nginx, qBittorrent, rTorrent, Syncthing) are still skipped: run `box upgrade <app>` to answer.
- Tautulli runs on the system Python on every supported OS (Tautulli supports Python 3.11 and newer): the install no longer builds Python 3.11 with pyenv on Debian 13, Ubuntu 24.04 and 26.04, which took the build toolchain and a 2023 Python that gets no security fixes any more. (#276)
- `box install transmission` also offers the Transmission PPA (Transmission 4.1, from its developers) on Ubuntu 26.04, as on Ubuntu 24.04, and `TRANSMISSION_SOURCE=PPA` works there: Ubuntu 26.04 always got Ubuntu's own package. Existing installs keep the source they have. On Ubuntu 26.04, swizzin's AppArmor rules now also let Transmission lock its config folder: Transmission 4.1.5 (the PPA's today) exited 15 seconds after starting without it. `box update` adds the rule on existing servers and restarts their running Transmission daemons once to load it.
- swizdash 0.1.30 (`box update`, then `box upgrade swizdash`): its root helper reads Sonarr's, Radarr's, Lidarr's, Prowlarr's and Mylar's files, API key and backups in the master's home, now that they are master only (#311), and no longer follows the owner an older install stored.
- swizdash 0.1.29 (`box update`, then `box upgrade swizdash`): a Master band in the menu, or a badge in the Mosaïque layout, says when the master is signed in.
- swizdash 0.1.28 (`box update`, then `box upgrade swizdash`): the swizzin panel leaves its catalog.
- swizdash 0.1.27 (`box update`, then `box upgrade swizdash`): every swizzin user logs in (see Changed); Tautulli opens at `/tautulli/` and Resilio Sync over HTTPS from its catalog entry.
- swizdash 0.1.26 (`box update`, then `box upgrade swizdash`): File Browser, Rapidleech and XMRig leave the catalog, since swizzin no longer has any script for them (#296).
- swizdash 0.1.25 (`box update`, then `box upgrade swizdash`): File Browser's catalog entry is kept for the servers that still run it, to stop or remove it from the dashboard, and Decluttarr's description no longer names Readarr.
- swizdash 0.1.24 (`box update`, then `box upgrade swizdash`): the list of settings backups no longer fails before the first removal from the page. The pinned checksum was checked against a rebuild of the tag.
- swizdash 0.1.23 (`box update`, then `box upgrade swizdash`): Home and the System menu warn of a pending reboot and of a disk 90% full or more; each service of an app has a Logs button with the end of its journal; a removal from the page first saves the app's settings to `/var/backups/swizdash`, root only, and refuses to remove it when that fails; System > Activity shows the top processes by CPU and memory. `box remove swizdash` keeps `/var/backups/swizdash` and says so. The pinned checksum was checked against a rebuild of the tag.
- swizdash 0.1.22 (`box update`, then `box upgrade swizdash`): the S.M.A.R.T. card asks every disk at once and lists a disk that does not answer as unknown instead of showing nothing. The pinned checksum was checked against a rebuild of the tag.
- swizdash 0.1.21 (`box update`, then `box upgrade swizdash`), from its security audit. Its root helper sends a password or an API key to a local port only when the listener there belongs to the app's user. It reads Bazarr's and Tautulli's configs, outside the homes, and runs git, as their owner. A local user can no longer block its installs and removals with a process named like a box script, and a Transmission password with a line break no longer reaches curl's config. It stops `smartctl`, `fail2ban-client`, `quota` and a stuck install or removal after a time limit: 2 hours for a job, which then says to run `dpkg --configure -a`. Each action and each refused request is written to `journalctl -u swizdash`. Its release archive is reproducible: the pinned checksum was checked against a rebuild of the tag. The install adds `iproute2`, whose `ss` the listener check uses. The full list is in swizzin-dashboard's CHANGELOG.
- The password hashes and app logins swizzin wrote with Python code inside shell strings, and the `deluge.Userpass.py`, `deluge.addHost.py` and `qbittorrent.Userpass.py` scripts, are now one Python module, `sources/python/swizlogin.py`, tested in the CI; the values read from XML files (*arr `config.xml`, Plex's `Preferences.xml`, Jellyfin's `network.xml`) go through an XML parser, `sources/python/swizxml.py`, instead of `grep` and `sed`. The autobrr, Netronome, qui and shinkro installs read the GitHub release with `jq` (`github_release_asset`), and the Cloudflare DNS step of `box install letsencrypt` reads and writes its JSON with `jq`: those installs now stop with an error when GitHub gives no matching download, where they went on with an empty URL. `python3` is now one of swizzin's base packages, installed by setup and `box update`. The files written stay the same.
- `sources/functions/pyenv` is now `sources/functions/python`: it holds the venv functions the Python apps use. A script of your own that sources the old path must use the new one.
- `apt_install_icu` (`sources/functions/apt`) installs the ICU library the .NET apps need: Jackett, Ombi and Sportarr share it instead of each having its own copy.
- rTorrent closes the torrents it is downloading when less than 5 GB is free on their disk (`close_low_diskspace`, checked every minute): a full disk makes rTorrent's writes fail, can crash it, and breaks the other apps on that disk. Seeding torrents keep running. ruTorrent shows such a torrent with the message "Low diskspace."; it does not start again on its own once space is freed: start it from ruTorrent.
- TCP congestion control is BBR with the fq queue (`/etc/sysctl.d/60-swizzin-bbr.conf`), set once by setup and by `box update`: the kernel default, cubic, slows down hard on every lost packet, BBR keeps uploads to far peers fast. Left alone where the admin already set the algorithm or the queue (running, or in `/etc/sysctl.conf` or `/etc/sysctl.d`), where the kernel has no BBR or a container refuses it; delete the file to go back to cubic at the next boot, swizzin does not write it again (`/install/.bbr.done`).
- rTorrent reads ahead the pieces it is about to upload (`pieces.preload.type.set = 1`, madvise): the `pieces.preload.min_rate` line swizzin wrote did nothing while preload was off. Fewer disk seeks when several peers download from a hard drive.
- ruTorrent's peer countries come from ruTorrent's own geoip plugin and DB-IP's free IP to City Lite database (CC BY 4.0, no account), downloaded to `/var/lib/swizzin-geoip` and refreshed monthly by `swizzin-rutorrent-geoip.timer`, instead of the third party geoip2 plugin, archived in 2023 with a database frozen then. The bottom bar credits DB-IP, as its licence asks. A database the admin set up at ruTorrent's default path (`/usr/share/GeoIP/GeoLite2-City.mmdb`, MaxMind's `geoipupdate`) is kept. ruTorrent no longer installs `geoip-database`: existing servers keep it, a new server with Deluge shows no countries in Deluge (its settings name that file). Peer comments are kept: both plugins use the same file in each profile.
- `box remove ffmpeg` removes the ffmpeg package `box install ffmpeg` installed. It refuses while ruTorrent, Navidrome, Dispatcharr, Superstation or Bazarr is installed, which need it (remove them first), and while apt would remove other packages with it; it warns that Sportarr and Medusa lose what they do with ffmpeg. Without `/install/.ffmpeg.lock`, an ffmpeg installed by hand with apt stays; one installed by hand before ruTorrent or Navidrome is not told apart, since they create the lock. Jellyfin, Emby, Plex and Listenarr ship their own ffmpeg and are not affected.
- LibreSpeed installs its latest release (`/srv/librespeed`) instead of a copy of the project's development branch, and `box upgrade librespeed` installs a newer one: nothing updated it before, security fixes included. The new files are prepared in `/srv/librespeed.new`, then swapped in; when the download fails, the installed version stays and keeps working. `index.html` is rebuilt as the install writes it, titled with the server name: changes made by hand to it, or to other LibreSpeed files, are lost at each upgrade.
- `box upgrade rclone` runs rclone's own `rclone selfupdate`, which checks the download against the release's signed checksums, then restarts the users' running mounts (`rclone@<user>`) so they use the new version: a file being read or written on `~/cloud` at that moment is cut off. Mounts that are stopped stay stopped. Nothing updated rclone before. When rclone is already the latest release, it says so and changes nothing. Its manual page (`man rclone`) keeps the install's version. `box upgrade --all` runs it too, so it also restarts the mounts when a new rclone release is out. A mount that does not come back makes the upgrade fail (`systemctl --failed 'rclone@*'`). An rclone older than 1.55 (2021) cannot update itself: run `curl https://rclone.org/install.sh | bash` once.
- `box upgrade nzbget` installs the latest NZBGet release when the installed one is older, and says so when it is already the latest: it only acted on NZBGet 21.1 and older, and printed nothing. The installer keeps each user's `nzbget.conf`, and each user's NZBGet restarts. `box upgrade --all` now upgrades it too.
- `box remove` of Ombi, Prowlarr and Sonarr can be run without its "purge the configuration?" question: `OMBI_PURGE`, `PROWLARR_PURGE` or `SONARR_PURGE` set to `yes` deletes the configuration, `no` keeps it. Without the variable and without a terminal (script, dashboard), the configuration is still deleted, as before.
- `box install plex` takes the claim token from `PLEX_CLAIM` without asking (empty: the server is not claimed).
- Mylar comes from its community fork, `MylarComics/mylar3` (0.9 and later), instead of `mylar3/mylar3`, which stopped at 0.8.3 (#224). When Mylar is already the latest release, the upgrade says so and changes nothing. Otherwise it downloads the new release while Mylar still runs, copies `config.ini` and `mylar.db` to `~/.config/mylar/swizzin-backup-<old version>` (as Mylar's owner; the new database cannot be read by an older Mylar), then swaps the code. When the new Mylar does not answer within 5 minutes, the old code, `config.ini` and `mylar.db` are put back; the Python packages the new release added to Mylar's venv stay. When the download fails, nothing changes. A Mylar that was stopped is started for that check, then stopped again. The installed version is in `/opt/mylar/.swizzin-version`, for the dashboard: a release archive has no `.git`. The `urllib3<2` and `standard-imghdr` packages swizzin added are no longer installed: the fork's requirements pin urllib3 themselves, and it no longer imports `imghdr`.
- `box install nextcloud` and `box remove nextcloud` run unattended: `NEXTCLOUD_DB_PASSWORD` answers the nextcloud database password, `NEXTCLOUD_MYSQL_ROOT_PASSWORD` the MariaDB root one (set it empty for an existing MariaDB whose root logs in through the socket), and `NEXTCLOUD_REMOVE_MARIADB=yes` or `no` whether the remove takes MariaDB away. A question with no input left stops the install with the variable to set, where it asked again forever, and an empty nextcloud database password is refused.
- `box install x2go` on Debian installs x2goserver from Debian (main), as on Ubuntu, instead of adding the x2go apt repository (packages.x2go.org) and its key from a keyserver: that repository has no x2goserver for Debian 13, and its `x2go-keyring` package made apt trust its key for every source (#279).
- The Superstation install ends by pointing to the public IPTV playlists of iptv-org (https://github.com/iptv-org/iptv/blob/master/PLAYLISTS.md), by country, language or category, to add to it (#270).
- Installs and upgrades that wait for an app to answer (Dispatcharr, Listenarr, Maintainerr, Notifiarr, Requestrr, Seerr, Sportarr, Superstation, Uptime Kuma, Komga, transfer.sh, Flood, Emby, NZBHydra, calibre-web) try at once, then every 2 seconds, within the same time limit: some waited 5 seconds before each try. When the app does not answer in time, the log gets one line with the last error, instead of one per try or none.

### Fixes
- `box chpasswd <master>` changes the password of calibre-web's `admin` account, which its install sets to the master's: it kept the old one. It changes it only while it is still the old password, and warns otherwise, so a password set by hand stays. If the master's password was changed before this version, change calibre-web's in calibre-web. `box chpasswd <master>` now also reminds to change the password in Emby, Jellyfin, Nextcloud and ZNC, as it already did for Kavita, Komga, Navidrome and Ombi: their install makes the master their admin with the master password (Emby and Jellyfin when swizzin finished their setup wizard, ZNC on an unattended install).
- `box install rtorrent` sets up rTorrent for every swizzin user, as Deluge, qBittorrent, Transmission and the other per-user clients do: it set it up for the master only, so a user added before the install never got an `rtorrent@<user>`, only those added after (`box adduser`). A user's own `.rtorrent.rc` it replaces is kept as `.rtorrent.rc.bak`. `box update` does not change existing servers: to give such a user their rTorrent, as root: `. /etc/swizzin/sources/globals.sh; bash /usr/local/bin/swizzin/install/rtorrent.sh <user> && systemctl enable --now rtorrent@<user>`.
- `box deluser`:
  - stops and disables every instance of the user's, also those an admin enabled by hand (`rclone@<user>`, `syncthing@<user>`, `jackett@<user>`): their boot link started them for the next account of that name;
  - clears their disk quota, which stayed on the uid the next account may be given;
  - refuses, before touching anything, a home with a disk mounted in it (deleting the home deleted what was on it). An rclone mount is let through: its unit ends it first, and a home still mounted is kept;
  - no longer kills the admin's own shell and itself when run from inside the user's home;
  - says which folders the home linked to on other disks: they stay.
- `box test` right after `box install` no longer fails while the app is still starting (#298): an app opens its port a few seconds after systemd calls it active (webmin, ZNC). For a service started less than a minute ago, the shared port, local address and nginx checks of the tests try again every 2 seconds until that minute is over; a service running for longer fails at once, as before.
- `RCLONE_ALLOW_OTHER=yes box install rclone` no longer leaves rclone failing: rclone reads every `RCLONE_*` variable as one of its own flags and rejects "yes", so every rclone command run with it still exported failed, `box upgrade rclone` included. The install and the upgrade now clear it before rclone runs. If you exported it in your own shell, run `unset RCLONE_ALLOW_OTHER` there too.
- `box rtx install-plugin ratiocolor` (installed with ruTorrent by default) and `install-plugin filemanager` say "already installed" when the plugin is there: ratiocolor failed with "Could not download" and exit code 1, and filemanager reported success, also when its download failed.
- `box install tautulli` works again on Debian 12: it stopped with `No password found for tautulli`, as `python3_venv` overwrote the install's `$user` (the master) with the venv's owner. It no longer changes the caller's variables (#276).
- Building qBittorrent or Deluge on a server that has the distribution's libtorrent (a Deluge or qBittorrent installed as `repo`) no longer takes the distribution's `python3-libtorrent` for a conflicting build: the check looked for the libtorrent-rasterbar 7 to 10 packages of releases swizzin no longer supports and never found the distribution's own (`libtorrent-rasterbar2.0` on Debian 12, `libtorrent-rasterbar2.0t64` on Debian 13 and Ubuntu 24.04 and 26.04; it now finds any `libtorrent-rasterbar<version>`), so a qBittorrent build offered to remove it and rebuild a `repo` Deluge from source, and stopped on a no. After a build, the distribution's libtorrent packages are also removed once no client from the distribution needs them, as was intended, each named in a message. Moving a `repo` Deluge to a built version no longer offers to keep the libtorrent already there: the distribution's Python binding goes with the distribution's Deluge, and Deluge would no longer start.
- The apt helpers no longer print `tac: write error: Broken pipe` after a package install or removal when box is started by a program that ignores SIGPIPE: the check for apt errors reads the log from its marker in one `sed` pass.
- `box deluser <master>` is refused again after a `box chpasswd <master>`: the refusal only ran when `/root/<master>.info` was missing, and `box chpasswd` writes that file, so the master's account and its home with every app's config could be deleted after one confirmation. `box deluser` also refuses a name that is not a valid user name.
- LibreSpeed (`/librespeed/`) asks for the site password (#257): anyone could use it and the server's bandwidth, up to 50 MB per upload request. `box upgrade nginx` rewrites the conf, hand edits included.
- `box chpasswd <master>` changes the password of the master's Organizr account (made at install), once Organizr's setup is done, written to its SQLite database as a bcrypt hash, as Organizr does (#258). It only warned to change it by hand. Other users' Organizr accounts are the admin's and stay as they are.
- `box remove syncthing` and `box remove transmission` ask before deleting the Syncthing keys, settings and index of the users it ran for (`~/.local/state/syncthing`, and `~/.config/syncthing` of v1) and Transmission torrents, resume files and stats (`~/.config/transmission-daemon`), default no; `SYNCTHING_PURGE` and `TRANSMISSION_PURGE` answer without a question (#253). They stayed with no way to delete them. Synced folders and `~/transmission` always stay.
- `box remove vsftpd` purges the package, so its PAM file, `/etc/ftpusers`, its start link and its log go too (#254). `box remove jellyfin` disables the service first, so no start link to a removed unit stays, and purges `jellyfin-web`, `jellyfin-ffmpeg<N>` and `jellyfin`, which it named wrongly so they were never purged; `jellyfin-server` is purged only when answered yes, since its purge deletes the library and the jellyfin account (#254). For the same reason `box remove plex` disables `plexmediaserver` first, `box remove quota` purges its package and `box remove webmin` disables its service and purges the package. `box install jellyfin` and `box install plex` enable their service, which the package would otherwise leave off after such a removal that kept the library. A server where the old removal already ran keeps what it left: `dpkg --purge vsftpd jellyfin-web jellyfin-ffmpeg<N> jellyfin` is safe, but `dpkg --purge jellyfin-server` or `plexmediaserver` deletes the library and the account.
- FileBrowser's install and upgrade extract only the binary into the master's `~/bin`, where `CHANGELOG.md` landed too (#255).
- `box remove quassel` disables `quasselcore` first, so no start link to the removed unit stays listed (#259).
- The version lookups on GitHub (latest release, release assets, tag lists with `git ls-remote`) give up after 30 to 60 seconds: a GitHub that never answered left `box install` and `box upgrade` waiting forever.
- `box remove tautulli` deletes `/opt/.venv` when no other Python app has a venv there (#260).
- The swizdash port (8444) limits each address to 5 requests a second, with a burst of 100, and answers 429 past that (#248): its password could be guessed as fast as nginx answered, and it is the master's, which also opens SSH and sudo. The limit counts every request, since nginx checks it before the password: an open dashboard page polls about once a second and loads some 20 files when it opens (hidden tabs do not poll), so one or two open windows stay far below. The swizdash service also gets `ProtectKernelTunables`, `ProtectKernelModules`, `ProtectControlGroups`, `LockPersonality`, `RestrictRealtime`, `SystemCallArchitectures=native` and `RestrictAddressFamilies` (#249), which bind its root helper too: `systemd-analyze security swizdash` goes from 8.6 to 7.2.
- `box remove nginx` no longer breaks FTPS on a server with vsftpd and a Let's Encrypt certificate (#223): vsftpd read the certificate in `/etc/nginx/ssl`, which the removal deletes, so it no longer started. It now goes back to the self-signed certificate (`ssl-cert`'s snakeoil), is restarted if it was running, loses its acme.sh post-hook, and a warning says `box install letsencrypt` gives the certificate back after `box install nginx`. ZNC keeps its own copy of the certificate; a warning says it is no longer renewed.
- `box remove deluge`, `box remove rutorrent`, `box remove qbittorrent` and `box remove transmission` take back the ACL entries that let nginx (the www-data account) read the folder of their web download listing (#239): `~/torrents/deluge`, `~/torrents/rtorrent`, `~/torrents/qbittorrent` or `~/transmission/downloads` of each user, and the folders above it inside the home (`~/torrents`) unless another installed client's listing still goes through them. The entries swizzin gives www-data there are now recorded in swizdb (`www-acl/<user>`), and only recorded entries are taken back. The home's own entry stays: every user gets it (`box adduser`). Folders given before this version are not recorded and keep their entries, which only let www-data read downloads nginx no longer serves: run `sudo box fix-downloads <user>` before `box remove <client>`, which records them so the removal takes them back. If the client is already removed, as the user: `sudo -u <user> setfacl -R -P -n -x u:www-data,d:u:www-data /home/<user>/torrents/deluge` (the client's folder), then `sudo -u <user> setfacl -P -n -x u:www-data /home/<user>/torrents` once no client under `~/torrents` keeps its listing. `box remove nginx` takes back ruTorrent's entries the same way, and `box deluser` every recorded entry of the user, also on a disk `~/torrents` links to.
- `box install x2go` on Debian no longer leaves `/tmp` at mode 755: `apt_key_install` reset the mode of the folder of the keyring it was given, and x2go gives it a temporary file in `/tmp`. Only root could then write in `/tmp`, and apt failed to check the signatures of its sources ("Unable to mkstemp /tmp/apt.sig"), so the x2go install itself failed. `apt_key_install` now creates a missing folder only. A Debian server where `box install x2go` was run since 2026-11-26 may still have `/tmp` at 755 (`stat -c %a /tmp`): a `/tmp` in RAM (Debian 13's default) is repaired by a reboot, otherwise run `chmod 1777 /tmp`.
- `box test` no longer reports failures for Medusa, SickChill, SickGear, Shell In A Box and X2Go when they work. Each has its own test: Medusa, SickChill and SickGear check their service, their port and their page through nginx (their port answers only under `/<app>/`), Shell In A Box its service, port 4200 and `/shell/` through nginx, X2Go its `x2goserver` service.
- `box test` no longer reports failures for Emby, Quassel, Resilio Sync (btsync), Flood, Organizr and Jackett when they work. The first five have their own test: Emby checks `emby-server`, Quassel `quasselcore` and its port from `/etc/default/quasselcore`, Resilio Sync `resilio-sync` and its web UI port from `/etc/resilio-sync/config.json`, Flood each user's `flood@<user>` and port, Organizr only its page through nginx (it has no service). Jackett's test keeps the cookies Jackett sets, which it requires.
- nginx is restarted 5 seconds after a crash, at most 5 times in a minute (`/etc/systemd/system/nginx.service.d/10-swizzin-restart.conf`, `Restart=on-failure`): Debian's and Ubuntu's unit has none, so every web app stayed down until nginx was started by hand. `systemctl stop nginx` still stops it, and settings made with `systemctl edit nginx` take precedence. The limit counts manual starts too: past it, systemd stops trying and refuses to start nginx, start it by hand a minute later or run `systemctl reset-failed nginx` first. To opt out, empty the file (an empty file keeps the package's behaviour, until nginx is removed).
- rTorrent is restarted 10 seconds after a crash, at most 5 times in 5 minutes (`Restart=always` in `rtorrent@.service`): it stayed down until restarted by hand, since screen exits cleanly when rTorrent dies. `systemctl stop` still stops it; quitting rTorrent from its screen (Ctrl+Q) now restarts it, stop it with `systemctl stop rtorrent@<user>`. The limit counts manual starts too: after 5 starts in 5 minutes systemd refuses to start rTorrent, wait 5 minutes or run `systemctl reset-failed rtorrent@<user>` as root.
- ruTorrent installs PHP's SQLite module (`php-sqlite3`), which the geoip plugin needs for the comments users write on peers: its log said "A required PHP extension is not installed (sqlite3)". `box update` installs it where geoip is installed.
- `box install letsencrypt` with Cloudflare creates the DNS record when asked to (it never did), as a DNS-only record (not proxied, so SSH, FTP and apps on their own port stay reachable), and leaves an existing record alone. The Cloudflare API key no longer shows in the process list during swizzin's API calls (acme.sh's own calls still pass it on the command line). An unreachable API, a zone not on the account or a hostname outside the zone stop the install with an error.
- `box rtx` offers to remove the plugins actually installed (ruTorrent 5's names, third party ones) instead of ruTorrent 4's list, and refuses other names with a non-zero exit. ruTorrent's libraries (`_task`, `_getdir`...) and `httprpc` are not offered.
- New ruTorrent users no longer get `$XMLRPCMountPoint = "/<user>"`, which named the removed `/<user>` location: ruTorrent's main config sets its default `/RPC2` again.
- The nginx locations that let the Sonarr, Radarr, Lidarr, Prowlarr and Bazarr APIs through without the site password match only `/<app>/api/...` (and Prowlarr's indexer feeds `/prowlarr/<id>/api`): any path starting with `/<app>/api`, such as `/sonarr/api-docs`, skipped the password too. The apps' API key still protects their API. Bazarr's and Prowlarr's API asked for the password, unlike the other apps: Bazarr's location turned off `auth_request` instead of `auth_basic`, and Prowlarr's regular expression was read as a literal path. They now answer API clients with the app's API key only, as Sonarr's does; Prowlarr's main location loses its `^~` for its API location to be checked. Prowlarr's indexer downloads (`/prowlarr/<id>/download`) still ask for the site password. A bare `/<app>/api` without the trailing slash now gets a redirect to `/<app>/api/`. The calendar feeds of Sonarr, Radarr and Lidarr skip the password again: the apps serve them at `/<app>/feed/v3/calendar/` (`v1` for Lidarr), which the old `/<app>/feed/calendar` location never matched, so calendar clients got the password prompt. Sonarr, Radarr and Lidarr now write the same nginx conf (Sonarr's main location gets their `^~`).
- `box remove nginx` puts FileBrowser Quantum back on its own port, open to the network at `http://<your server>:<port>/`, behind its own login, the master's password, which then crosses the network unencrypted (the port is shown): it stayed on 127.0.0.1 under `/filebrowserquantum/`, out of reach. Every trusted proxy is removed with nginx's, also those added by hand. `box install nginx` moves it behind nginx again.
- qui, autobrr (`autobrr` and `autobrrctl`), Netronome and shinkro binaries in `/usr/bin` belong to root (mode 755): their release archive was extracted as root straight into `/usr/bin`, and tar kept the owner recorded in the archive (UID 1001 for these releases). On a server where that UID is an account, that user could replace a binary that root runs (`box chpasswd`, `box adduser`) and every user's service: a local root escalation. Installs and upgrades now extract the archive in a private folder and install only the binaries, so qui, autobrr and Netronome no longer drop `LICENSE`, `README.md` and `THIRD_PARTY_NOTICES` in `/usr/bin`. Navidrome had the same problem: `box upgrade navidrome` left `/opt/navidrome/navidrome`, which the master's service runs, owned by the archive's UID. Its files now belong to root (Navidrome writes only in `~/.config/navidrome`). The qbittorrent-cli binary (`qbt`) packaged with a compiled qBittorrent, the Boost sources compiled for libtorrent, and the Sonarr, Radarr, Lidarr, Prowlarr and Jackett archives are extracted as root's files too, and the qBittorrent package no longer ships qbittorrent-cli's `LICENSE` in `/usr/bin` (it leaves the next time qBittorrent is compiled).
- An app user can no longer get code run by root or by another app. `/opt/.venv`, the folder holding the Python apps' venvs, belonged to the user of the last Python app installed (the master, or `swizzin` for the panel), who could swap the venv of any other app, the panel's included. It now belongs to root, each venv still to its app's user, who also creates it. The installs, upgrades and update checks of Mylar, SABnzbd and SickGear run pip as the venv's owner instead of root (and refuse a venv root owns), and report a pip failure; Mylar's install and upgrade unpack its release in a folder only root can reach, then give it to Mylar's owner, and `box upgrade sabnzbd` reads SABnzbd's version as the master. NZBGet's installer runs as each user into their `~/nzbget`, and the NZBGet, Mylar and SABnzbd downloads go to a new folder only root can write: they used fixed names in `/tmp`, where any local user could put their own file first. `box upgrade sabnzbd` keeps the current version when the download or the extraction fails: the new one is extracted next to it, then swapped in. Tautulli's account is created before its venv, which stayed root's on a new server. `box update` warns about any link in `/opt/.venv`.
- Several apps no longer let the first visitor take their admin account, and no longer answer the network without a login (issue #185). The admin is now the master, with the master password, set at install without the password ever on a command line; when the master has no password, the Jackett, Nextcloud and Tautulli installs stop and the other apps stay closed. **Navidrome** and **Ombi** start on 127.0.0.1, get the master as their admin, and only then open: on `/navidrome/` and `/ombi/` behind nginx, or on their own port without it. While that fails they stay behind the site password (or on 127.0.0.1 without nginx), and `box update` tries again. `box chpasswd` reminds you to change their password in their own settings. **Tautulli** gets the master's login in its `config.ini` before its first start (Tautulli 2.19 otherwise sets a random one it only writes in its log); `box chpasswd` keeps it in sync while it is the master's. **Jackett** gets its admin password written in its config before its first start: the request the install used to send after 10 seconds was refused (401) and left Jackett with no password, its configuration and API key open to anyone. Behind nginx Jackett now listens on 127.0.0.1 only (`AllowExternal` off), where its port 9117 used to skip the site password; `box chpasswd` keeps its password in sync, and `box remove jackett` stops it before deleting its config, which it used to write again when it stopped. The **Quassel** core is set up at install with an SQLite storage and the master as its account (a core kept by an earlier install keeps its storage, the master's account gets the master password), where the first Quassel client to connect used to create its admin; `box chpasswd` changes that account's password (the core restarts). **Nextcloud** now sets itself up during the install, with the master as its admin, the server's address, `localhost` and the site's server names as its trusted domains, while only the install's own request can reach `/nextcloud` (from the server itself, with a random token nginx checks, in an nginx file only root reads until the setup is done): its setup page let anyone choose the admin and the database, and a failed setup page shows the passwords it was given. Behind NAT, add your public address: `sudo -u www-data php /srv/nextcloud/occ config:system:set trusted_domains 5 --value=<host>`. If the setup fails, the install stops, Nextcloud stays closed to the network, and `box remove nextcloud` takes it away before a new try. The install no longer prints the database password. **Organizr** is reachable only from the server while the install runs its setup wizard, then stays behind the site password if that failed (or when the master's password equals its name), where a failed install request left the wizard open to anyone; the next `box update` after the setup takes the site password away. `box remove nginx` now puts Jackett, Navidrome, Ombi and Tautulli back on their own port, open to the network once they have their login, where they stayed on 127.0.0.1; a Navidrome or Ombi without an admin yet stays on 127.0.0.1 and says so (`box update` makes the master its admin and opens it). On an existing server `box update` makes the master the admin of a Navidrome or Ombi that has none yet, while they run (it creates a local Ombi admin next to a Plex-only one), and until then keeps the site password in front of them, or moves them to 127.0.0.1 without nginx; and puts the site password in front of an Organizr whose setup is not done.
- NZBGet, Sonarr, Radarr, Lidarr, Prowlarr and Syncthing now keep a login of their own: other local accounts (a second SSH or SFTP user) can no longer use them without a password. Behind nginx these apps listened on 127.0.0.1 with their own login turned off and relied on the site password alone, but a local account connects to 127.0.0.1 directly, without going through nginx. From there it could control the master's apps and read their API keys and their indexer and Usenet server credentials:
  - NZBGet: its default `AuthorizedIP=127.0.0.1`, which let every local account in without any password, is emptied at install. Its systemd unit no longer stops and reloads NZBGet through NZBGet's own client, which cannot log in with that random login (every stop failed and left the unit failed): systemd stops it with SIGTERM. NZBGet gets a random password (ControlUsername is the master's name, ControlPassword 48 hexadecimal characters in `~/nzbget/nzbget.conf`, readable by the master and root only). It is not the master's swizzin password and `box chpasswd` does not change it. nginx sends it to NZBGet (`/etc/nginx/conf.d/0-nzbget-auth.conf`, readable by root only), so the browser still asks once. Without nginx, NZBGet no longer keeps its published default login (`nzbget`/`tegbzn6789`): log in with the master's name and that password. Apps that send downloads to NZBGet (Sonarr, Radarr, Prowlarr, nzbhydra) must now have the master's name and that password in their NZBGet download client settings, or NZBGet refuses them. Do not change the password in NZBGet's Settings > Security: nginx keeps sending the old one and NZBGet then refuses the master. If it was changed, root runs `. /etc/swizzin/sources/globals.sh; bash /etc/swizzin/scripts/nginx/nzbget.sh && nginx -t && systemctl reload nginx` to send the new one.
  - Sonarr, Radarr, Lidarr and Prowlarr behind nginx use their login page (Forms) with the master's name and password, written to their database as a hash, and changed by `box chpasswd` (unless the admin gave the app a login of another name, which is left alone). After the site password, the app asks for the same login once per browser: tick "Remember me" to keep it 7 days. Their API, used by the other apps with the API key, does not change. If the master's password cannot be found, the app keeps no login and the install says so. `box install nginx`, and the app's nginx setup when run again, keep a login already on (swizzin's or one the admin chose) instead of writing the master's over it. Their installs now also install python3, which writes the login.
  - Syncthing's web page asks for the master's login, changed by `box chpasswd`. nginx passes it on, so there is still a single prompt.
- Bazarr, the Calibre content server, Medusa, SickChill, SickGear, Mylar and NZBHydra now have a login of their own, and so do Sonarr, Radarr, Lidarr and Prowlarr installed without nginx (#217). They had none: behind nginx, any other local account (a second SSH or SFTP user) used them on 127.0.0.1 without the site password, and without nginx anyone on the network did. From there it read their indexer, Usenet and download client credentials and the Sonarr and Radarr API keys Bazarr shows, and behind nginx changed or deleted the Calibre library (`--enable-local-write`, now dropped). The login is the master's name and password, set at install without the password on a command line, and changed by `box chpasswd` while the login has that name (a login of another name is the admin's and is left alone). Without the master's password the install says the app has no login.
  - Behind nginx, Bazarr, the Calibre content server, Mylar, NZBHydra and SickChill check the login nginx asked for (basic), which nginx passes on: the browser still asks once. Medusa and SickGear show their own login page after the site password. Clients using their API with its key are not affected.
  - Where the apps keep it: Bazarr an unsalted MD5 in `config.yaml` (its own format), NZBHydra a bcrypt hash in `nzbhydra.yml` with every area restricted (search, details and downloads, indexer selection, stats, admin), the Calibre content server its own user database `~/.config/calibrecs/server-users.sqlite` (the library user's, in a folder of mode 700), Mylar its `config.ini` in `~/.config/mylar`. Medusa, SickChill and SickGear keep it in clear in `/opt/<app>/config.ini`, as they do any password set in their settings: `/opt/<app>` becomes its owner's only (mode 700), where every local account read it. The other accounts of the Calibre user database and of NZBHydra stay as they are.
  - `box chpasswd` now also changes the SABnzbd password (the master's) and the Bazarr, Calibre content server, Medusa, Mylar, NZBHydra, SickChill and SickGear ones; Sonarr, Radarr, Lidarr and Prowlarr follow their owner's password without nginx, the master's behind it.
  - `box test bazarr`, `box test calibrecs` and `box test nzbhydra` check that the app asks for its login (401 on its port without it: Bazarr and NZBHydra at their base path, still `/bazarr/` and `/nzbhydra/` after `box remove nginx`; the Calibre content server on its data, `ajax/library-info`, as its index page answers without it), where the generic test of the first two failed on that login; `box test sickgear` takes SickGear's login page, which answers 401, for a working app (through nginx, `/sickgear/` must answer without following its redirect to that page); `box test sonarr`, `radarr`, `lidarr` and `prowlarr` check their login without nginx too.
  - `box remove nginx` puts these apps, Sonarr, Radarr, Lidarr, Prowlarr and SABnzbd back on every address at the same path (`http://<your server>:<port>/<app>/`, the address is shown; the Calibre content server at the root, `http://<your server>:8089/`), where they stayed on 127.0.0.1, out of reach. Each user's NZBGet with a password goes back on its own port too, HTTP and HTTPS, as installed without nginx. An app with no login yet gets the master's first (Sonarr, Radarr, Lidarr and Prowlarr: their owner's, which also replaces the master's login nginx asked for when another user owns the app; SickChill, which indents the keys of its `config.ini`, is now seen to have its login, where it stayed on 127.0.0.1); one that still has none stays on 127.0.0.1 with a warning. Their passwords then cross the network unencrypted.
  - The Flood users' instances still have no login until the first visitor registers one: this is not changed here.
- The Organizr install no longer says "Organizr database set up and configured" when Organizr refused its setup: it says so, with Organizr's answer in the log, and the warning to finish the setup behind the site password follows as before.
- Bazarr's config folder (`/opt/bazarr/data/config`), which holds the Sonarr and Radarr API keys, is readable by its owner only; every local account could read it.
- `box remove nginx`, which also removes Organizr, moves Organizr's files (`/srv/organizr`, with its settings, and `/srv/organizr_db`) to `/root/organizr-saved` (mode 700): they stayed in `/srv`, which a later `box install nginx` serves to anyone without a password, so Organizr's PHP source and login log (and the database of a set-up Organizr) could be downloaded. On a server where nginx was already removed and installed again, move or delete them by hand.
- `box remove organizr` deletes `/root/.organizr`, which kept the API key, hash key and registration password the install generated. On a server where Organizr was already removed, delete it by hand: `rm -f /root/.organizr`.
- `box test nextcloud` no longer fails once Nextcloud is set up: it sent the site password, which Nextcloud took as a login of its own (401), and now checks `status.php` without it, which fails when the database is down. The remove also takes away `php-gd`, and `php-mysql` unless Organizr is installed; the install no longer adds `libxml2-dev`. On a server where Nextcloud was installed before this fork's security fixes, `/root/logs/swizzin.log` (readable by root only) holds the nextcloud database password in clear: delete the line `Database password:` from it.
- Passwords and keys no longer show in the process list (`ps`, which every local account can read) while box runs: `box test` (the site password, for every app checked through nginx, and the user's password for autobrr, Deluge, netronome, qBittorrent, qui and Transmission), the File Browser install and `box chpasswd`, The Lounge, Organizr (the master password and its API and hash keys), Nextcloud's database setup and removal (the MariaDB root and nextcloud passwords), the SABnzbd install, the Plex claim token and the plex.tv token it gets, and the qui install. They go to the program on stdin, in the environment, or as a bcrypt hash. A Nextcloud database password with a `'` no longer breaks the SQL that creates its user. File Browser now gets the bcrypt of the password through an export and import of its users (its command line takes only plain passwords), and new installs keep File Browser's own minimum length (12) for passwords changed in its UI. The Lounge refuses a user with no password instead of creating an account that takes an empty one. qui reads the password as one word: its install, and `box adduser`, skip a user whose password has a space, with a warning, and leave qui stopped for them (change the password with `box chpasswd`, then run `/usr/local/bin/swizzin/install/qui.sh <user>`). Nothing to do on existing servers. Shinkro (its install, `box adduser` and `box chpasswd`) gets the argon2id hash it checks written into its database, as the user: its own command line takes only plain passwords. The `argon2` package is installed by `box install shinkro`, and `box adduser` (no longer by `box chpasswd`, which now only warns when it is missing), and `box remove shinkro` removes it when the shinkro install brought it; one that was there before, or came with an earlier shinkro install, stays, with a message. `box chpasswd` hands qui the password on stdin; like the qui install, it leaves a password with a space unchanged, with a warning.
- `box remove nginx` keeps PHP while Nextcloud is installed, with a warning: it removed PHP-FPM and Nextcloud's PHP modules under it. Nextcloud cannot be reached without nginx: its nginx config is kept in `/root/nextcloud.nginx.conf`, which `box install nginx` puts back in `/etc/nginx/apps/` (no nginx script writes it again); `box remove nextcloud` deletes that copy. On a server where nginx was already removed and installed again, move `/root/nextcloud.nginx.conf` to `/etc/nginx/apps/nextcloud.conf` and run `systemctl reload nginx`.
- `box remove nginx` no longer removes `ssl-cert`, and with it every package that depends on it: cups (printing), `postgresql-common` and so PostgreSQL (Dispatcharr's database), and others, and the certificate vsftpd uses. A warning names any other package removing nginx takes with it. PHP is removed only when no other package depends on it (a PHP site on Apache, phpMyAdmin): otherwise it stays, `/etc/php` included, with a warning naming those packages. A server where `box remove nginx` already ran may have lost such packages: `zgrep -A4 'Commandline: apt-get remove.* ssl-cert$' /var/log/apt/history.log*` shows the `Remove:` line of what apt removed with it, and `apt install <package>` puts each back (`box install nginx` does not).
- `box remove nginx` warns where Kavita, Komga, Gotify and Shell in a Box are now, as it does for FileBrowser Quantum: Kavita, Komga and Gotify on `http://<your server>:<port>`, plain HTTP, so their passwords cross the network unencrypted, Shell in a Box on port 4200 without the site password in front of its login. Kavita and Komga without an admin yet stay on 127.0.0.1 and say so: `box upgrade kavita` or `box upgrade komga` makes the master their admin and opens them. Kavita and Komga are started again only if they were running.
- `box install nginx` with Bazarr already installed puts it on 127.0.0.1 under `/bazarr/` again: Bazarr turns its `config.ini` into `config.yaml` at its first start, and the nginx script still edited the ini ("sed: can't read ... config.ini"), so Bazarr stayed on every address at the root, out of reach of `/bazarr/`. It now edits `ip` and `base_url` of the `general` section of `config.yaml`, as Bazarr's owner. On a server where this happened, run `box update` then `bash /etc/swizzin/scripts/nginx/bazarr.sh && systemctl reload nginx` (it restarts Bazarr).
- Netdata behind nginx listens on 127.0.0.1 only, as intended: Netdata 2.x ships no `netdata.conf`, so the nginx setup gave up with a warning, the install still said it succeeded, and Netdata answered the network on port 19999 without a password (`http://<server>:19999/` showed the server's state to anyone). The nginx setup now writes `bind to = 127.0.0.1` in the `[web]` section of `netdata.conf`, creating the file when there is none and warning when it replaces another address, then checks after the restart that Netdata listens on 127.0.0.1 only; the install fails, with Netdata and its updater timer stopped and disabled, when it cannot; the install also fails when Netdata's install script does. Netdata installs from its stable channel (`--stable-channel`), no longer from its nightly builds. `box remove netdata` purges Netdata's packages (the uninstaller only removed them, leaving its apt source and its masked `netdata.service` and `netdata-updater.timer`) and deletes the `netdata` user and group: after such a removal, a reinstall left the updater timer masked and Netdata stopped updating itself. `box remove nginx` warns that Netdata cannot be reached without nginx: it has no login, so it stays on 127.0.0.1. A server already on the nightly channel stays on it: `box remove netdata` then `box install netdata` moves it to stable (its settings and history are deleted). Gotify and Mylar installs now also fail when their nginx setup does, instead of reporting success.
- `box install duckdns` leaves nothing behind when DuckDNS refuses the token: `/opt/duckdns/duck.sh`, which holds the token, and root's cron job stayed in place without a lock, so `box remove duckdns` could not clean them. The cron job is now added only once DuckDNS has answered OK. An invalid domain name or token stops the install with a non-zero exit (it exited 0 on a bad domain); the domain may be typed in capitals or list several subdomains separated by commas, and the token is no longer shown while typed. The install, the cron job and `box remove duckdns` check DuckDNS's certificate (`curl -k` sent the token to any server answering for www.duckdns.org), and `duck.sh` is readable by root only. Unattended installs read `DUCKDNS_SUBDOMAIN` and `DUCKDNS_TOKEN` (see `unattended.example.env`); the old `duck_subdomain` and `duck_token` still work. `box test duckdns` checks the cron job and that DuckDNS answered OK to the last update (`/opt/duckdns/duck.log`), without contacting DuckDNS.
- `box install letsencrypt` applied to the main site (`LE_DEFAULTCONF=yes`) changes its `server_name` only once the checks have passed, and puts the old one back if the certificate is not issued or installed: a refused install (Cloudflare refusing the TLD, a failed API call, a failed challenge) left the main site answering for the new name. An empty or invalid domain name is refused before anything changes. When the certificate is not issued without the main site, nginx is started again.
- `box install jellyfin` no longer makes the master's TLS private key (`~/.ssl/<master>-self-signed.key`) and its `.pfx` readable by the master's group, where older installs put the media servers (Plex, Emby, Airsonic, Calibre-web): any of them could read the key of the certificate Jellyfin, FileBrowser and NZBGet serve. Jellyfin reads the `.pfx` through its own ACL. `ls -l` still shows `r` for the group on these files while Jellyfin has its ACL (the `+` after the mode): `getfacl` shows `group::---`.
- Installing Deluge, or adding a user while Deluge is installed (`box adduser`), no longer opens every user's `~/.config` to other accounts: Deluge's setup set it, and `~/.config/deluge`, to mode 755, so www-data and rutorrent, which can list the homes, could read the configs other apps keep there (Sonarr's or Radarr's `config.xml` with its API key, for instance) until the next `box update` closed it again. `~/.config` now stays at 700. The repo install and `box upgrade deluge` no longer print `rm: cannot remove '/etc/init.d/deluged'` where the package ships no init script, and both end with a success line. Deluge no longer puts its ltConfig plugin in `/etc/skel`, which gave every account created later with `useradd -m` (znc, for instance) a `~/.config/deluge`.
- Deluge's setup (`box install deluge`, and `box adduser` while Deluge is installed), Deluge's `box chpasswd` and `box remove deluge` no longer let a user make root overwrite, delete or take over files outside their home: the setup wrote `core.conf`, `web.conf`, `hostlist.conf` and `auth` in each user's `~/.config/deluge` as root, then ran `chown -R` on `~/.config/`, following any link the user had put there (`~/.config` pointing to `/etc`, for instance, gave them `/etc`); `box chpasswd` edited `web.conf` and `box remove deluge` deleted `~/.config/deluge` as root the same way. These files and `~/dwatch`, `~/torrents/deluge` are now created, edited and deleted as the user, so a link only reaches the user's own files, and nothing is chowned any more. The four config files are created at mode 600 (Deluge rewrites them with its own mode when it saves them). `box adduser` no longer creates `~/.config` as root and chowns it, which followed a link left in an existing account's home: it is created as the user. Resilio Sync's install no longer ends `chown -R` on the master's `~/.config` with a slash, which followed a link there the same way. Nothing changes on servers already installed.
- Resilio Sync (btsync) has a web UI login from the install on: the master's name and password, kept in sync by `box chpasswd`, stored as a salted SHA-256 in `/etc/resilio-sync/config.json` (readable by root and the group Resilio Sync runs as only). Without one, whoever opened `http://<server>:8888` first set up the instance. The web UI moves to HTTPS (`force_https`), so that password does not cross the network in clear: open `https://<server>:8888` and accept the browser warning, the certificate is Resilio's own self-signed one, not your site's. Resilio Sync no longer lets you change that login in its Settings > Web UI. The install refuses when the master's password cannot be read. `box remove btsync` also deletes its apt source and signing key, and asks before deleting its folder list and settings in `~/.config/resilio-sync` of the master (`BTSYNC_PURGE=yes` or `no` answers without a question).
- `box install jfago` no longer leaves jfa-go stopped, and no longer opens its setup page to the network behind nginx. The install wrote `url_base` into `/opt/jfago/config/config.ini`, as root, right after starting jfa-go: when that came first, jfa-go skipped its setup page, could not log in to a Jellyfin server it had never been given, and stopped after a minute; otherwise the setup page opened on port 8056 for everyone, but sent its requests under `/jfa-go/`, where they found nothing, so it could not be saved from a browser. The install no longer writes the config: jfa-go writes its default one at its first start and opens its setup page, which asks no login, so whoever reaches it first picks the Jellyfin server and the admin. That page only answers at the root, never under `/jfa-go/`, so nginx cannot put the site password in front of it (the page's own requests carry a token header the site password would replace). With nginx, jfa-go now only answers on 127.0.0.1 (`-host 127.0.0.1` in `/etc/systemd/system/jfago.service.d/swizzin-nginx.conf`): open the setup page through an SSH tunnel, `ssh -L 8056:127.0.0.1:8056 <user>@<your server>` then `http://localhost:8056`, set "Reverse Proxy subfolder" to `/jfa-go`, and jfa-go is then on `https://<your server>/jfa-go/` with its own login. Until the setup is done, every account and service on the server can reach 127.0.0.1:8056. If the subfolder was left empty, run `bash /etc/swizzin/scripts/nginx/jfago.sh`, which sets it once the setup is done and restarts jfa-go. Without nginx, jfa-go stays on port 8056 for everyone, setup page included: finish the setup right after the install. `box install nginx` moves an installed jfa-go to 127.0.0.1; `box remove nginx` puts it back on port 8056 once its setup is done, and leaves it on 127.0.0.1 until then. `box test jfago` skips the check through nginx until the setup is done. `box remove jfago` also removes crudini, which only jfago installs. On a server installed before this fix, jfa-go's setup page may have been reachable on port 8056 by anyone, its save request (`POST /config`) included, which needs no login.
- `box install calibreweb` sets the Calibre library and the admin password again. calibre-web 0.6.27 no longer takes the library from its setup form without a login, so the install said "Library set" and left it empty; and the admin kept the default password `admin123`, reachable from the web (`/calibreweb/` has no site password), when the master password did not meet calibre-web's rules (8 characters, a digit, a lower and an upper case letter, a special character). The install now writes both into calibre-web's `app.db` while it is stopped, as the calibreweb user: the master password, of any strength, hashed as calibre-web does and passed on stdin, where it was on the command line, visible to every local account in the process list. It stops with an error, before installing anything, when the password of `CALIBRE_LIBRARY_USER` cannot be found (`/root/<user>.info`), and leaves calibre-web stopped and disabled when it cannot set the password. A library calibreweb cannot read (no `metadata.db` yet, or no access: `box media-access calibreweb <folder>`) is left to set in its Admin page, with a warning.
- `box remove calibreweb` also deletes `/usr/local/bin/kepubify`. Before deleting the calibreweb account, it gives the files calibre-web wrote in the Calibre library (the books it added) to the library's owner, and takes the account's ACL entries off the library and its parents (the home): both stayed under the account's number, for the next system account given that number. Entries given with `box media-access calibreweb` on other folders stay. `box remove jellyfin` likewise takes Jellyfin's entries off the master's `~/.ssl`, which its install gave it; the folders given to Plex, Emby or Jellyfin with `box media-access` are not recorded, so their entries stay after the app is removed. On a server where calibreweb was already removed, find the leftover number with `getfacl -p "/home/<user>/Calibre Library"` (a `user:<number>` line), then run as root `chown -R --from=<number> <user>: "/home/<user>/Calibre Library"`, and as that user `setfacl -R -x u:<number>,d:u:<number> "/home/<user>/Calibre Library"` and `setfacl -x u:<number> /home/<user>`.
- Calibre-Web converts books for Kobo readers again (#277). The install put kepubify 3.1.2 of 2020, built for amd64 on every server (arm64 cannot run it), in `/usr/local/bin/kepubify`, where calibre-web never looks: it only runs a kepubify named `kepubify-linux-64bit` or `-32bit`, and finds it by itself in `/opt/kepubify` at its first start. `box install calibreweb` now installs kepubify's latest release for the server's architecture as `/opt/kepubify/kepubify-linux-64bit` (on arm64 too, for that name), before calibre-web's first start, with `/usr/local/bin/kepubify` linked to it; `box remove calibreweb` deletes both.
- `box update` runs calibre-web's pip as the calibreweb user instead of root, which left root's files in `/opt/.venv/calibreweb`. The install keeps the optional packages within the versions `requirements.txt` allows (certifi went past them), so `box update` no longer reinstalls the requirements right after an install.
- Root no longer creates, writes, edits or chmods files inside a user's home, and no longer runs an app's own command there (#195, #182): a user who replaced a file or folder of their home with a link to a system file (`~/.config -> /etc`) made root write, change the mode of, or give them that file during an install, `box adduser`, `box chpasswd`, `box install nginx` or `box remove nginx`. It is now done as the user, so such a link only reaches what the user could already change. This covers the installs of rTorrent, Transmission, WireGuard (its keys are now generated in memory and written as the user), Flood, autobrr, Netronome, qui, shinkro (its `setup`), Sonarr, Radarr, Lidarr, Prowlarr, Mylar, Navidrome, SABnzbd, Jackett (its release is extracted as the master), NZBHydra, File Browser (its CLI, which root ran from the master's `~/bin`, now runs as the master, also in `box upgrade filebrowser` and its nginx setup), FileBrowser Quantum, Komga, Gotify, Resilio Sync, transfer.sh, Jellyfin's certificate and the self-signed certificate of NZBGet and File Browser (`~/.ssl`); the nginx setup of autobrr, Netronome, qui, shinkro, Mylar, NZBHydra, SABnzbd, Komga, FileBrowser Quantum and Bazarr's old `config.ini`; Komga's return to its own port by `box remove nginx`; the database backup `box upgrade komga` makes, and the marker Komga and Kavita leave once they have an admin; rTorrent's `.rtorrent.rc` conversion by `box update` and `box upgrade rtorrent`; and the autobrr, Netronome and qui password changes of `box chpasswd`; `box remove` of autobrr, Netronome, qui, shinkro, Flood, qBittorrent and File Browser deletes the users' folders as the user. The installs of Decluttarr, Dispatcharr, Gotify, Listenarr, Notifiarr, Requestrr, Seerr, Sportarr, Superstation and Uptime Kuma no longer create `~/.config` as root. The File Browser nginx setup refuses a port that is not a number, since it reads it from the master's database. `box test deluge` and `box test delugeweb` read the users' Deluge configs as the user. Installs no longer `chown -R` the folders they create, which now belong to the user from the start. Nothing to do on existing servers; if `box chpasswd` reports that autobrr, Netronome or qui could not change a password, a file of their folder was left to root by an earlier `box chpasswd`: `find /home/<user>/.config/<app> ! -user <user>` lists it, give it back with `chown -h <user>: <file>`.
- `box chpasswd` no longer shows the qBittorrent password hash in the process list (`ps`, readable by every local account) while it writes it: the hash goes through the environment. The MD5 password of qBittorrent older than 4.2.0, which no supported system can install, is gone, with the password reset `box upgrade qbittorrent` did when moving past 4.2.0.
- A user could make root run any command: the Transmission install, and `box adduser` with Transmission installed, compared the ports of every `/home/*/.config/transmission-daemon/settings.json` as root, and bash runs a command hidden in such a value (`x[$(cmd)]`); `box install nginx` with Flood ran each user's `~/.config/flood/env` as a script, as root. Both are now read as the user, swizzin users only, and only a plain port number is used. The nginx setup of autobrr, Netronome, qui and shinkro, and `box test` of autobrr, Netronome, qui, Transmission and Flood, read the users' ports the same way and skip a user whose port is not a number, with a warning, where they wrote whatever the file held into nginx's config. Nothing to do on existing servers.
- `box adduser` starts a per-user app for the new user only when its setup for that user succeeded, and warns otherwise ("<App> was not set up for <user> and is not started"): a qui whose setup stopped on a password with a space started anyway, on every address, with no account. This now holds for every per-user app: rTorrent (its folders or `.rtorrent.rc`), Deluge (`core.conf`, `web.conf`, `hostlist.conf` or `auth`), Flood (its port file), Transmission (its folders or `settings.json`), NZBGet (its installer, or its random login: NZBGet's published default one stayed), qBittorrent, autobrr, Netronome, qui and shinkro. When a user's `~/.config` could not be written (a link to a folder they cannot write), Deluge and Flood were started anyway and failed, and Transmission ran on its defaults (web interface on every address, no login) and wrote those defaults over the user's `settings.json` when it stopped. `box install transmission`, `deluge` and `flood` skip such a user the same way. The Lounge warns when it could not add the user (no password), and `box adduser` no longer tries to start a `lounge@`, `organizr@` or `wireguard@` service, which does not exist. WireGuard stops with an error for a user who cannot create `~/.wireguard`, where its keys went nowhere. A user whose home belongs to root (an SFTP chroot) cannot get per-user apps: root no longer writes in a user's home.
- Files root rewrites for a user (app configs, Deluge's and Transmission's, Jackett's `ServerConfig.json`, Tautulli's `config.ini`) are written to a new file then renamed over the old one, keeping its mode (so the user must be able to write in its folder: a user whose home belongs to root, such as an SFTP chroot, no longer gets `.rtorrent.rc` updated): a full disk or a failed write no longer leaves an empty or cut config, and a FIFO put in place of the file no longer blocks box (5 s limit). `box chpasswd` warns when it could not change the autobrr, Netronome, Deluge, Transmission or qBittorrent password, and starts Deluge and Transmission again only if they were running; Tautulli's login is set only when every key could be written. The nginx setup of autobrr, Netronome, qui, shinkro, Komga and FileBrowser Quantum warns when it could not move the app to 127.0.0.1.
- `box install navidrome` and `box install kavita` leave the app closed, with a warning, when it already has an account swizzin did not make (someone reached it first): check its users, then `box update` (Navidrome) or `box upgrade kavita` opens it. `box install navidrome` then ends with an error (exit code 1, so the dashboard shows a failure), as whenever the master could not be made its admin; its lock stays, for `box remove navidrome` and `box update`.
- `box install quassel` keeps the core from starting before it is set up: the package started it unconfigured on every address, where the first client to connect could create its admin.
- `box install nextcloud` stops with an error when the database or its user cannot be created, where it went on to a setup that failed later: before anything is downloaded, when the MariaDB root password is wrong or a `nextcloud` database or user is already there (left by an earlier install: the message gives the two statements that drop them), and after creating them, checked by a query rather than mysql's exit code. Only the error codes of mysql reach `/root/logs/swizzin.log`: a failed `CREATE USER` wrote the statement there, the Nextcloud database password with it. The Nextcloud nginx config, which keeps Nextcloud closed until its setup is done, is written before the files are put in `/srv/nextcloud`: for 2 to 3 seconds the default site served them without the site password (`index.php` as plain text). `box remove nextcloud` drops the `nextcloud` database and user also when it removes MariaDB (`NEXTCLOUD_REMOVE_MARIADB=yes`), through root's socket login: apt keeps `/var/lib/mysql`, where the next install found them; where they cannot be dropped, it says so. a `server_name` with a `*` (`*.example.com`) becomes a trusted domain as written instead of matching files of the current folder. `box remove nextcloud` no longer leaves Nextcloud marked installed when removing its PHP packages fails. The install also stops with an error, its nginx config removed, when `/srv/nextcloud` is already there (left by an earlier install: remove it first), where it moved the new release inside it, into `/srv/nextcloud/nextcloud`.
- Netdata behind nginx: its nginx setup waits up to 60 seconds, instead of 15, for the restarted Netdata to listen before checking it is on 127.0.0.1 only: a slower restart stopped the setup with an error while Netdata was fine.
- A qBittorrent built from source (`box install qbittorrent` with a compiled version) warns and goes on without qbittorrent-cli (`qbt`) when its download or extraction fails, where the failure went unnoticed.
- `box install sonarr`, `radarr`, `lidarr` and `prowlarr` stop with an error before downloading anything when the owner cannot create `~/.config/<App>` (a link put there): the install went on, left `/opt/<App>`, an enabled unit crash-looping and the owner stored in swizdb, with no lock for `box remove`, and a later install reused that owner. The owner is now stored only once that folder exists.
- `box install bazarr` reads the Sonarr and Radarr port, URL base and API key as the user who owns them (their `config.xml`), and from that owner's home: it read the master's as root, so a Sonarr or Radarr owned by another user was not linked.
- `box remove transmission` deletes each user's `settings.json` as the user, and `box remove calibrecs`, `box remove jackett` and `box remove navidrome` delete `~/.config/calibrecs`, `~/.config/Jackett` and `~/Jackett`, and `~/.config/navidrome` as their user: root followed a link the user had put in place of `~/.config`. Nothing to do on existing servers.
- `box remove nginx` names the address Transmission and the Deluge web interface move to (`http://<your server>:<port>/transmission/web/`, `https://<your server>:<port>` with Deluge's self-signed certificate), as it does for the other apps that go back to their own port.
- Builds and downloads run as root no longer use fixed names in `/tmp`, which any local account can create first: rTorrent and libtorrent (rTorrent's), libtorrent-rasterbar and qBittorrent, Deluge and its libtorrent binding are built in a private folder (`mktemp -d`, root only, deleted afterwards), where a user who made `/tmp/dist`, `/tmp/libtorrent` or `/tmp/rtorrent` first could swap what root compiled, packaged and installed with `dpkg -i`. The Calibre and rclone installers, and kepubify (Calibre-Web), ran a file the user had planted when the download could not overwrite it; Nextcloud was unzipped in `/tmp/nextcloud`, Calibre-Web in `/tmp/calibrewebdir`. The release archives of Sonarr, Radarr, Lidarr, Prowlarr, Bazarr, Emby (install and upgrade), NZBHydra (upgrade), autobrr, Netronome, qui, shinkro, Navidrome, qt6-swizzin and zlib-ng, and the PHP file `php-fpm-cli` hands PHP-FPM (ruTorrent's opcache reset), now get a private temporary file. These temporary files and build folders are now deleted also when the install, upgrade or build fails, where each failed run left its own in `/tmp` (a memory-backed tmpfs on Debian 13; hundreds of MB for a libtorrent or qBittorrent build, about 250 MB for Nextcloud's zip). rTorrent's download now stops with an error when it fails, where the build went on, and so does the build of Deluge's libtorrent binding, which went on to packaging. Nothing to do on existing servers: a folder an earlier failed run left in `/tmp` (`tmp.*`, root's) goes at the next reboot.
- File Browser: its install and `box chpasswd` could not create the master's account (`failed to create user home dir: [/]: mkdir .: permission denied` in the log): File Browser's root is relative (`.`), and its CLI ran from root's working folder, which the master cannot read. It now runs from the master's home, the service's working folder. A File Browser installed with that error has no account for the master: `box chpasswd <master>` creates it. If removing the account made with a throwaway password fails, box now says so.
- Uptime Kuma, Listenarr, Superstation, Dispatcharr and Seerr keep their HTTPS port across `box remove nginx` and `box install nginx`: it was read back from their nginx site, which the removal deletes, so they came back on a new random port. The port is kept in swizdb (`<app>/nginx-port`) and reused when nothing else listens on it, and `box remove <app>` forgets it.
- `box rtx install-plugin`, `install-theme` and `remove-theme` end with a non-zero exit when a name is unknown or a theme cannot be downloaded, as `remove-plugin` does: they printed the error and exited 0. `remove-theme` also refuses names outside its theme list, which could point it at another folder (`box rtx rmt ../..`).
- `box remove nginx` keeps swizdash, which only listens on a local socket, running with a warning that it cannot be reached without nginx; `box install nginx` brings it back. `box test swizdash` and `box test dispatcharr` without nginx fail with a message saying so instead of a raw grep error or an empty port. `box remove nginx` also deletes the empty `/srv/fancyindex`, and `box install nginx` no longer prints FileBrowser's log lines.
- `box upgrade --all` run twice no longer downloads and restarts the same release again. autobrr, Netronome, qui and shinkro record the release they install (install and upgrade) in `/install/.<app>.tag` and skip the upgrade when it is still the latest; the first upgrade of each on an existing server downloads once more, to record it. `rm /install/.<app>.tag` then `box upgrade <app>` forces a new download of the same release. swizdash skips its upgrade when the pinned version is already in `/opt/swizdash`. `box update` changes PHP's config only when a setting differs, restarts PHP-FPM only when `/etc/php` changed and reloads nginx only when `/etc/nginx` changed, where it restarted both at every run. The netdata nginx script reloads nginx itself when it writes its config, which it relied on that restart for.
- `box test rutorrent` checks that ruTorrent reaches each user's rTorrent (it asks rTorrent's transfer totals through ruTorrent, as each user): it only loaded the static page, and passed with rTorrent or PHP stopped.
- `box test` names a socket or timer unit as it is (`swizdash.socket not active!`), instead of adding `.service` to it.
- `box remove znc` deletes `/etc/systemd/system/znc.service`. `box install znc` copies the Let's Encrypt certificate into ZNC: it checked for nginx under a wrong name, so the certificate only came at the next `box update`.
- `box remove panel` deletes `panel.service` and the `swizzin` system account (with its access to the users' homes). A `swizzin` account that is a user of the box is never deleted. `box remove tautulli` deletes its `tautulli` system account too (after an earlier removal: `userdel tautulli`).
- `box remove nginx` keeps the panel whole and warns that it cannot be reached without nginx: it deleted the panel's sudo rules, so the panel kept running on 127.0.0.1 without being able to start or stop services.
- Webmin's nginx setup no longer writes an empty `referers=` line in `/etc/webmin/config` (a leftover with no effect, left in place on existing servers).
- `box remove nginx` left autobrr, calibre-web, The Lounge, Netronome, qBittorrent, qui, shinkro, File Browser, Jellyfin, Webmin and Flood on 127.0.0.1, out of reach. Each now goes back on every address, on its own port, and is restarted only if it was running; the warning names the address: `http://<server>:<port>/netronome/`, `/qui/` and `/shinkro/` for each user, `http://<server>:<port>/` for each user's autobrr, qBittorrent and Flood, port 8083 for calibre-web, 9000 for The Lounge, `https://<server>:<port>/filebrowser`, `https://<server>:8920/jellyfin/` and `https://<server>:10000/` for Webmin (any account with sudo logs in). autobrr moves to the root of its port: its base URL only works behind nginx. Some stay on 127.0.0.1 with a warning while opening them would let anyone in: calibre-web while its admin has the default password admin123 or while that cannot be checked, Jellyfin while its first-run wizard is open, Flood while a user has not made their Flood account (the first visitor would make it), Syncthing while its web page has no login. Syncthing goes back on `http://<server>:8384/` with its own login. Jellyfin also answers on `http://<server>:8096/jellyfin/`, plain HTTP, which the warning names. ruTorrent, which needs nginx and goes with it, now says so. `box install nginx` puts them all back behind the site, and now also moves a Flood installed without nginx back to 127.0.0.1, where it stayed open to the network. `box upgrade nginx` no longer adds calibre-web's `-i 127.0.0.1` and Webmin's lines once more at each run, The Lounge's config is edited as its own account, the Jellyfin nginx setup no longer leaves a `/etc/jellyfin/network.xmlE` copy, and an autobrr installed without nginx is at the root of its port, where its page could not load. Nothing to do on existing servers.
- A yes/no question with no default answer no longer repeats forever when there is no terminal (dashboard, cron, `ssh` without `-t`), which filled `/root/logs/swizzin.log`: the install now stops at once with an error naming the question. The question a Deluge or qBittorrent build asks when it finds a shared libtorrent can be answered with `LIBTORRENT_REBUILD=yes|no`, and WireGuard's interface question with `WIREGUARD_INTERFACE`, which must name an interface of the server (see `unattended.example.env`). The Deluge install stops when its version menu gets no answer (no terminal and no `DELUGE_VERSION`) instead of going on with no version.
- `box adduser` no longer re-runs the whole ruTorrent install for the new user: it writes that user's ruTorrent conf and profile only, and no longer restarts the php-fpm every PHP app shares (ruTorrent, Organizr, Nextcloud...), which cut the requests they were serving. It now warns when the new user's ruTorrent setup fails; it reported success whatever happened.
- `box test` checks ffmpeg (`ffmpeg -version`, it checked nothing), fails when a user set up for rTorrent has `rtorrent@<user>` not enabled (it was skipped), checks qui at its `baseUrl` (`/qui/`; it asked `/`, which answers 404) and no longer says Listenarr's login is off when Listenarr is only stopped.
- ruTorrent's DB-IP database is downloaded when swizzin lives under `/root` (setup.sh run from a copy there): `swizzin-rutorrent-geoip.service` had `ProtectHome=yes`, which hid its script, so it failed every day and ruTorrent showed no countries. The unit now runs a copy of the script, `/usr/local/sbin/swizzin-rutorrent-geoip`, and keeps every home and `/root` hidden (#241). `box update` rewrites the unit, and refreshes the copy when the script changes.
- `box remove` of an app whose service failed or exited with an error when stopped (Bazarr), and `box deluser` for the deleted user's services, no longer leave them listed in `systemctl --failed`. Units already listed: `systemctl reset-failed`.
- `box install ffmpeg`, `box upgrade nginx`, `box upgrade rtorrent` and `box upgrade rutorrent` end with a success line.
- Deluge, rTorrent and qBittorrent builds stop with an error when packaging or installing the build fails, instead of going on or installing an older package; a failed Deluge build no longer removes the installed Deluge first (when switching from the distribution's Deluge, its daemon and web packages are still removed before the new package is installed). Nothing to do on existing servers.
- calibre-web: the install stops, before changing anything, when `/opt/calibreweb` already exists instead of putting the new code inside it; delete `/opt/calibreweb` and `/opt/.venv/calibreweb` before installing again.
- Bazarr, Resilio Sync, File Browser, File Browser Quantum, Gotify, Jackett, Komga, Lidarr, Mylar, Navidrome, NZBHydra2, SABnzbd and transfer.sh stop their install when they cannot create the master's folders, and Transmission stops setting up a user when its incomplete or watch folder cannot be created, instead of going on with a broken config.
- Organizr and LibreSpeed: their nginx config is written before their code reaches `/srv`, and LibreSpeed's install and upgrade unpack the new release in a folder nginx cannot read, so their code is never served as plain files while it is put in place.
- `box install nginx`: when Nextcloud is installed but its nginx config was not kept by `box remove nginx`, Nextcloud is blocked instead of served as plain files (its `config.php` holds the database password); run `box remove nextcloud` then `box install nextcloud`.
- `box remove plex` removes the Plex apt source and signing key, and stops before deleting the data if the package could not be removed. It now asks before deleting Plex's library database, metadata and settings in `/var/lib/plexmediaserver` (default no; `PLEX_PURGE=yes` or `no` answers without a question). Kept, they stay with the `plex` account that owns them, for a later `box install plex`. On a server where Plex was already removed, delete `/etc/apt/sources.list.d/plex.list` and `/usr/share/keyrings/plexmediaserver.v2.gpg` by hand.
- ZNC's Let's Encrypt certificate is written by the znc account, no longer by root: `box update` rewrites the renewal hook acme.sh keeps for the main certificate (`Le_PostHook` in `/root/.acme.sh/<host>/<host>.conf`, other commands in it kept) and copies the certificate into `/home/znc/.znc/znc.pem` again. The old hook used a `{key,fullchain}` that acme.sh's `sh` does not expand, so each renewal emptied `znc.pem` instead of renewing it; and the vsftpd and ZNC hooks were not saved at all when their encoded form held a `/`. Nothing to do; if `box update` warns that the certificate could not be copied into ZNC, give the file back with `chown -h znc: /home/znc/.znc/znc.pem`.
- `box install` and `box upgrade` of Kavita, Decluttarr and Dispatcharr no longer let the master steer root through a link in their folder under `/opt`: Kavita's new release is given to the master before their old config moves in, and its settings are written as the master (install, `box install nginx`, `box remove nginx`); the Decluttarr and Dispatcharr builds are taken away from the master before root walks them to own them, without `chown -R`/`chmod -R`, and a build root cannot take over now stops the install or upgrade, the running version kept. `box update` gives the master's `~/.config` back to them the same way when it belongs to another account. Nothing to do.
- `box remove` of Deluge (`~/dwatch`), FileBrowser Quantum, Gotify, Komga, Mylar, NZBGet, NZBHydra, Resilio Sync, rTorrent (`~/.rtorrent.rc`), transfer.sh and WireGuard deletes the users' files as the user: a user who replaced `~/.config` with a link made root delete the folder of the same name elsewhere. A folder that could not be fully removed, such as files another account wrote in it, is now named in a warning instead of being left silently. Nothing to do.
- WireGuard reports a user whose tunnel (`wg-quick@wg<uid>`) does not start, and `box adduser` then says it was not set up; it said "Enabled" whatever happened. `box install wireguard` now fails, with no lock written, when no user's tunnel starts, and stops with an error naming `WIREGUARD_INTERFACE` when there is no terminal to choose the network interface, instead of going on with an empty one.
- `box upgrade kavita` stops with an error, and puts the running Kavita back, when `/opt/kavita/config` is a link: root followed it, and the master (or Kavita, which runs as the master) could make root drop a file in any folder, `/etc/swizzin` included. Make it a folder again, then run the upgrade again. Kavita's port and settings are read as the master, and a port that is not a number is refused. Nothing to do otherwise.
- Flood installed without nginx no longer listens on every address while a user has no Flood account: the first visitor of that user's page made the account and got their torrents. `box install flood`, `box adduser` and `box upgrade flood` keep every user's Flood on 127.0.0.1 (one unit serves them all) while any user has none, with a warning giving the SSH tunnel to make it, and open them once every user has one. `box adduser` no longer adds `--host=0.0.0.0` to `flood@.service` once more for each user. A server already running Flood without nginx is not changed until one of those commands runs: check each user has made their Flood account.
- `box remove znc` takes ZNC's certificate copy out of the Let's Encrypt renewal hook (`Le_PostHook` in `/root/.acme.sh/<host>/<host>.conf`, other commands kept): it kept running as the deleted znc account and failed at every renewal.
- `box remove ombi` and `box remove webmin` also delete their apt signing keys: Ombi's and Webmin's keyring. On a server where they were already removed, run as root `rm -f /usr/share/keyrings/{ombi,webmin}-archive-keyring.gpg`.
- `box remove ombi` keeps Ombi's users, requests and settings (`/etc/Ombi`) unless you answer yes. It used to delete them by default, also from the dashboard, where no question can be asked. `OMBI_PURGE=yes` still deletes them without asking.
- `box remove radarr`, `box remove lidarr` and `box remove quassel` ask whether to delete the app's data: `~/.config/Radarr`, `~/.config/Lidarr`, and the Quassel core's accounts, networks and logs in `/var/lib/quassel`. They always stayed before. `box remove sonarr`, `box remove prowlarr` and `box remove readarr` now keep their `~/.config/<App>` unless you answer yes. They used to delete it by default, also from the dashboard, where no question can be asked. Prowlarr and Readarr deleted it as root; it is now deleted as its owner. `RADARR_PURGE`, `LIDARR_PURGE`, `QUASSEL_PURGE`, `SONARR_PURGE`, `PROWLARR_PURGE` and `READARR_PURGE` (yes or no) answer without asking.
- `box remove vsftpd` takes `systemctl restart vsftpd` out of the certificate's acme.sh post-hook, which failed at each renewal once vsftpd was gone.
- `box media-access` records the folders it gives an app, and `box remove plex`, `box remove emby`, `box remove jellyfin` and `box remove calibreweb` take those ACL entries back before the account is deleted (for Plex, Emby and Jellyfin once the package is uninstalled: a failed uninstall keeps the entries and their record, and the app keeps its folders). The entries otherwise stayed under its uid, for the next system account given that number. Folders given before this version are not recorded and keep their entries: find them with `getfacl -p <folder>` (a `user:<number>` line) and remove them as the folder's owner with `setfacl -R -x u:<number>,d:u:<number> <folder>`.
- `box remove nextcloud` without a terminal (dashboard, `ssh` without `-t`) stops with an error, removing nothing, unless `NEXTCLOUD_MYSQL_ROOT_PASSWORD` (empty when root logs in through the socket) or `NEXTCLOUD_REMOVE_MARIADB=yes` is set. It used to delete Nextcloud and its lock while failing to drop its database, which made a later install stop on it. It now stops before asking whether to remove MariaDB.
- `box remove emby` stops with an error, keeping its data and lock, when `emby-server` could not be uninstalled. It asks before deleting Emby's library database, metadata and settings in `/var/lib/emby` and `/etc/emby-server.conf` (default no; `EMBY_PURGE=yes` or `no` answers without a question). Kept, they stay with the `emby` account that owns them.
- `box remove jellyfin` stops with an error, keeping its data and lock, when the `jellyfin` package could not be uninstalled, and takes its ACL entries back only once it is (a failed uninstall kept running without them, and their record was lost). It now asks before deleting Jellyfin's library database, metadata and settings in `/var/lib/jellyfin` and `/etc/jellyfin` (default no; `JELLYFIN_PURGE=yes` or `no` answers without a question). Kept, they stay with the `jellyfin` account for a later `box install jellyfin`.
- Flood no longer lets another local account (a second SSH or SFTP user) make a user's Flood account before them. Flood listened on 127.0.0.1 with no account until the user's first visit, and whoever called it first became its admin and could point it at that user's rTorrent, which runs commands as that user. Install and `box adduser` now make the account: the user's swizzin login, admin, connected to their rTorrent socket (without rTorrent, pick the client in Flood's settings). `box chpasswd` keeps its password in sync while Flood runs; a password changed in Flood by hand stays, with a warning. When the account cannot be made (see the log), that user's Flood is stopped, where it stayed running with no account: `box adduser` leaves it stopped ("Flood was not set up for <user>"), and `box install flood` also disables it and prints the command to retry. Without nginx, a user's Flood listens on 127.0.0.1 while its account is being made, even when the other users' are on every address.
- Organizr's automatic setup during `box install organizr` works again: the installer's request sent two Content-Type headers and a false `Content-Encoding: gzip`, so Organizr read no field and answered "[dbName] cannot be empty".
- `box install duckdns` without a terminal and without `DUCKDNS_SUBDOMAIN`/`DUCKDNS_TOKEN` exits with an error instead of reporting success with nothing installed.
- A failed `box install wireguard` (kernel module missing, or no user's tunnel started) takes back only what that run added: the packages it installed (ones already there stay), the users' tunnels it wrote (`/etc/wireguard/wg<uid>.conf` and `wg-quick@wg<uid>`), `/etc/wireguard` if it created it, and its IP forwarding setting, with forwarding turned back off only if it was off before. It no longer runs `box remove wireguard`, which deleted all of `/etc/wireguard`, removed WireGuard packages the admin already had and turned IP forwarding off. The users' `~/.wireguard` folders stay; the next install writes over them.
- `box remove transfersh` reads `TRANSFERSH_PURGE=yes|no` instead of asking whether to delete the shared files.
- `box remove` of calibrecs, decluttarr, filebrowser, flood, jackett, navidrome, qbittorrent and sabnzbd warns when a folder in the user's home could not be fully deleted.
- `box test` no longer passes a per-user app whose unit failed to be enabled: autobrr, Deluge, Flood, Netronome, NZBGet, qBittorrent, qui, rclone, ruTorrent, shinkro, Transmission and WireGuard skip only a user the app was never set up for (no config file of it in their home; for rclone, no `gdrive` remote in `~/.config/rclone/rclone.conf`; for WireGuard, no `/etc/wireguard/wg<uid>.conf`), and fail when a user it was set up for has its unit not enabled or not running. autobrr and Netronome are queried at their base path (`/autobrr/`, `/netronome/`), where the port root answered 404. `box test quota` checks that user quotas are on, `box test calibre` that `calibredb` runs and the library has its `metadata.db` (not checked for a library skipped at install with `CALIBRE_LIBRARY_SKIP=true`; a missing library folder only warns), and `box test organizr` fails while Organizr's setup page is still open. The rclone install now says `systemctl enable --now rclone@<user>`: a mount only started fails `box test rclone`, enable it.
- autobrr, Netronome, qui, shinkro, the Calibre content server, Calibre-Web, Flood, jfa-go, SickGear, Transmission and qBittorrent are restarted 10 seconds after a crash (`Restart=on-failure`); Medusa, SickChill and Tautulli always (`Restart=always`: systemd cannot tell their crash from a clean exit), so their own Shutdown button now restarts them, `systemctl stop` still stops them. shinkro and jfa-go wait for the network at boot (`network-online.target`), where shinkro crashed fetching its database. Stopping Bazarr no longer leaves it in `systemctl --failed` (`SuccessExitStatus=156`).
- `box upgrade nginx` restarts an app only when it changed its config or unit, and leaves a stopped app stopped: before, every app behind nginx was restarted at each run, and calibreweb, kavita, komga, jellyfin, jackett, mylar, FileBrowser and FileBrowser Quantum were started even when they had been stopped. The SickChill, SickGear, Medusa and Tautulli configs are now written as their owner. A base URL the app writes back in its own form (Tautulli's and Medusa's unquoted or with slashes, Mylar's with a trailing slash) counts as unchanged. Sonarr, Radarr, Lidarr, Prowlarr and Readarr get their `config.xml` rewritten only when its address (127.0.0.1), port, URL base (with or without slashes), login or API key is wrong, so a setting changed in their Settings stays until then (their branch and log level are kept even then), and they are restarted once when their login is set too. ruTorrent no longer restarts PHP-FPM, which every PHP app shares, at each run: only when its pool changes. Shell in a Box is restarted when it still listens on every address, as a run interrupted before its restart left it. Nothing to do on existing servers.
- `box adduser` no longer restarts the other users' NZBGet, Transmission, Flood or autobrr/qui/netronome/shinkro: only an instance whose config had to change is restarted. A new Transmission user now always gets its web interface moved to 127.0.0.1.
- `box chpasswd` warns when The Lounge, the Deluge web interface or qBittorrent refuses the new password (it used to leave Deluge's or qBittorrent's web password empty when its hash failed), and when the system or web (htpasswd) password could not be changed. It no longer prints the user's `id` line.
- The installs of Jackett (download and extraction checked), Organizr (no curl output on the terminal) and Mylar (pip output in the log) report their failures. The qBittorrent, quota, WireGuard and x2go installs and the Calibre, Emby, File Browser, The Lounge, Mylar, NZBGet, NZBHydra, panel, qBittorrent and SABnzbd upgrades end with a success line. A failed File Browser or NZBGet upgrade now exits with an error. `box remove organizr` works without fail2ban, and the Organizr install skips its fail2ban jail when fail2ban is missing. The autobrr install and `box adduser` write `autobrrctl`'s output to the log instead of the terminal.
- The Transmission nginx setup gives up after about 20 seconds when a user's Transmission does not stop: its wait loop never counted (it added text, not numbers) and waited forever.
- `box remove calibre` removes Calibre without a terminal (dashboard, `ssh` without `-t`): Calibre's uninstaller reads its question from the terminal, so it removed nothing there, yet the lock was deleted and the removal reported a success. It now runs in a terminal of its own (`script`), answers yes to its only question (remove the e-book file icons), and the removal fails, lock kept, when `/opt/calibre` or `calibredb` is still there. A server where Calibre was "removed" the old way still has `/opt/calibre`: run `/usr/bin/calibre-uninstall` as root from a terminal.
- `box install quota` no longer edits the wrong `/etc/fstab` lines and leaves no `/etc/fstabe` copy (its `sed -ie` made one; delete it by hand). It changes only the line of the chosen mount point (comments and other lines that merely contain `/ ` or `/home ` are left alone, and it stops when there is not exactly one), adds the quota options once, also when an earlier install stopped halfway, and puts the line back and stops when the mount point cannot be remounted with quotas (not ext4), so the next boot does not fail on it. Quotas are turned on for the chosen mount point (it always used `/`). `QUOTA_MOUNT=root` or `home` answers the mount point question.
- `box remove quota` turns user quotas off and deletes the quota file (`aquota.user`) before removing the package, and puts ruTorrent's own diskspace plugin (`plugins/diskspace/action.php`) back: quotas stayed on until the next reboot, and the file stayed on the disk.
- With quota installed, `box adduser` without a terminal no longer prints a quota size error: `QUOTA_SIZE` (500GB, 2TB, max) gives the new user's quota, a terminal asks it, and without one the user gets no limit (`max`).
- The temporary 2 GB swap file that the Deluge and qBittorrent builds create on servers with less than 4 GB of memory (`/.swapfile`) was readable by every account, so the memory swapped into it was too, and it stayed on for good. It is now root's only (mode 600), and turned off and deleted after a successful build.
- `box adduser` no longer wipes the IRC networks of the other users of The Lounge: it rewrote every user's account file with no network, where it was meant to add the new user only. It also never writes over an account that already exists. Networks already lost cannot be brought back: add them again in The Lounge.
- `box install medusa`, `sickchill` and `sickgear` disable every one of the other two that runs (they share port 8081), where they disabled only one, and `box install jellyfin` now sees a running Emby (it looked for an `emby` unit, Emby's is `emby-server`). `<APP>_DISABLE_OTHER=yes` (`MEDUSA_`, `SICKCHILL_`, `SICKGEAR_`, `EMBY_`, `JELLYFIN_`) disables the other app without a question, any other value stops the install, and a refusal now says why the install stopped. The Medusa install's success line no longer says "Medua".
- `box remove wireguard` purges the WireGuard packages, leaving no `rc` line in `dpkg -l`.

## [3.15.0] (Feb 12 2026)

### Removed
- @flying-sausages: Remove mango (#1263)
- @flying-sausages: remove: autodl (#1253)
- @brettpetch: delete(readarr): Retirement of readarr due to metadata issues. (#1241)

### New
- @s0up4200: feat: Netronome (#1244)
- @s0up4200: feat: qui (#1256)

### Fixes
- @s0up4200: fix: include netronome in user management scripts (#1257)
- @flying-sausages: fix: bad grep in calibreweb udpater (#1260)
- @flying-sausages: fix: calibre libxcb-cursor0 dependency (#1259)
- @the-mann: Fix Kobo Sync (#942)
- @brettpetch: bugfix(deluge): Ensure that python3-packaging is installed (#1271)

### DX
- @flying-sausages: formatting upgrade (#1248)
- @flying-sausages: Add shellcheck source comments (#1279)
- @flying-sausages: fix editorconfig shfmt support (#1278)


## [3.14.0]

## Aug 16, 2025

### New

- @brettpetch:    feat(nzbget): Add upgrade path to nzbget.com (#1222)
- @martylukyy:    feat(qbittorrent): add support for 5.1.x (#1226)
- @stickz:        rTorrent: Add support for 0.15.1 (#1207)
- @stickz:        rTorrent: Add support for v0.15.5 (#1239)
- @stickz:        rTorrent: Add 0.15.3 UDNS support (#1231)

### Fixed

- @brettpetch:    Sabnzbd: Fix base_url (#1225)
- @brettpetch:    fix(deluge): Deluge 2.2 Support (#1227)
- @brettpetch:    fix(utils): Increase RAM requirements for compiled (#1230)
- @brettpetch:    @pre-commit fix: sync client_body_buffer_size with main config (#1200)
- @daniel:        @pre-commit-fix syncthing apt url (#1197)
- @brettpetch:    hotfix(tautulli): Python 3.12 not supported (#1240)

## [3.13.0]

## Nov 15, 2024

### New:
- qBittorrent 5 support for Bookwork+ and Noble+ distributions
- rTorrent 0.10.0 support

### Removed:
- Buster support

### Fixed:
- deps: ensure cron is installed
- ruTorrent: v5 compatibility
- noble: box update bug
- sonarr: fix long interactive searches
- qBittorrent: Backport ssl validation fix to v4.6.7


## [3.12.0]

## June 22, 2024

### New:
- Ubuntu Noble support

### Fixed:
- Libtorrent will use boost 1.85 on bookworm and newer distros
- Libtorrent version string grep
- Install rsyslog explicitly for fail2ban
- qbittorrent: add qt6-base-private-dev depedency

## [3.11.1]

## March 12, 2024

### SECURITY:
 - Pyload has been removed from installation due to a Remote Code Execution vulnerability (CVE-2023-0297). Existing users will be encouraged to uninstall the software with every box update. This is a major issue, please remove. You've been warned!

### Fixed:
 - curl: scripts may use the wrong path (/usr/bin/curl) if curl has been previously primed during execution of the scripts and which caches its path. Clear the hash table for curl after we compile it ourselves to prevent odd errors.

## [3.11.0]

## Feb 17, 2024

### New:
- Sonarr v4 support :tada:

### Changed:
- nginx: stop version emission
- boost: more robust mirror fallback mechanisms
- curl: upgrade to 8.4
- box: package descriptions have been updated
- node: bump to 20.x LTS

### Fixed:
- rutorrent: country flags
- autobrr: issue with package selection during install
- navidrome: fails to download on arm64
- netdata: install/remove url
- nzbhydra: java variable resolution
- nzbhydra: use python wrapper for launching
- nzbhydra: upgrader issues
- rtorrent: build flag issues
- rtorrent: remove piece boundary fix
- rtorrent: pin xmlrpc to rev 3212
- fpm: fix dotenv dependency issue in focal/buster
- nginx: fancyindex installation (note, it should fix existing installs if you haven't touched anything)


## [3.10.0]

## November 6, 2023

## SECURITY

> [!WARNING]
> All btsync/rslsync users are encouraged to check their installations to ensure they have a Web UI password set. You can do so from the Settings > Web UI. This issue should be resolved moving forward. New installations should once more prompt username/password generation on first setup.

- btsync/rslsync: we were made aware that new installs of resilio haven't been prompting users to create passwords. To be clear, this is a regression, as previous behavior prompted the user to create a password on first setup. It was identified the the "Skip EULA" config option was causing this behavior and has been removed. An update script will run to remove this option from existing configs, but it may not trigger password creation.

### Changed:
- rtorrent: stickz commited a bunch of performance related patches. Enjoy!
- qbittorrent: builds for 4.6 have been enabled but not thoroughly tested. Feel free to report any issues

### Fixed
- qbittorrent: overzealous grep will continue to warn you of "misconfigurations" despite having the desired bind config set.
- npm: swapped from script to repo method of initializing npm and nodejs
- calibre-web: don't set proxy_bind (fixes issue with ipv6)

## [3.9.2]

## September 16, 2023

### Meta/Development:
- Update pre-commit.ci integrations
- Update contributing.md
- Remove feathub link from issue template

### Changed:
- nginx: dhparam generation will now happen asyncronously
- tautulli: now uses a venv, updated buster to use pyenv
- rtorrent: xmlrpc will now track super-stable
- rtorrent: added PGO build option

### Fixed:
- curl: regression with gcc12 on jammy
- curl: fix potential unzip issue
- qbit: expand qt6 deps (packages were split)
- qbit: fix deps for focal
- qbit: don't bind to `*` if nginx is installed. Warn existing users of this (mis)config
- arrs: allow access for /feed/calendar via nginx
- nginx: maintained update code
- nginx: fix package errors during remove
- pyload: fix pycurl install
- rtorrent: various fixes
- jfago: will no longer run as root

## [3.9.1]

## July 16, 2023

### Development:
- add pre-commit.ci integration

### Fixed:
- mango: stop offering to install mango on arm because it's unsupported
- updates: add echos to all update actions
- rtorrent: build shared libs for curl (should fix compile errors related to zlib)
- rtorrent: autoremove after repo clean (should fix segfaults related to xmlrpc-c)

## [3.9.0]

## June 26, 2023

### New:

- os: bookworm support
- os: use gcc-12 in Jammy

### Changed:

- deluge: compile flags are more optmized
- qbittorrent: use O3 compile flag

### Fixed:

- nzbhydra: broken variable
- mylar: urllib3 pip depends
- curl: use cmake
- curl: don't use curl to install curl
- rtorrent: udns can't use ipv6

## [3.8.0]

## May 4, 2023

### New:

- rtorrent: add UDNS install option
- rtorrent: compile a fancier, featureful version of curl

### Changed:

- rutorrent: enable localhostedmode (will load much faster now!)
- autodl: change some downloading logic
- rutorrent: install ffmpeg by default
- rutorrent: update config for v4.1.4

### Fixed:

- let's encrypt: respects ecc certs for hooks
- sabnzbd: python packaging logic for v4 (python3 < 3.8)
- bazarr: python packing logic improvements and remove EOL support (python3 < 3.8)
- rtorrent: limit piece preloading to torrents uploading at 50KB/s+ (no updater script for this. [It's a simple config change if you want this](https://github.com/swizzin/swizzin/commit/cd3519824a8b7dc631d2d709533024533c87aac8))
- nginx: remove duplicate packages from install params
- rutorrent: arm64 support for filemanager (reinstall the plugin if this is you)

## [3.7.1]

## April 15, 2023

### Updated
- rutorrent: version 4.0.2, 4.0.3 compatibility

### Fixed
- rtorrent:
  - resolve lockfile crash
  - patch xmlrpc-c for newer architectures
  - support 10gbit throttles
  - lower repo priority on the installation options
- nextcloud: version pinned everything except jammy
- lounge: remove problematic `npm config set`

## [3.7.0]

## April 2, 2023

This release is mainly aimed at improving the ruTorrent issues as a result of a recent surge in development, but a few other improvements made it in as well.

### New
- New application: jfa-go

### Changed
- qbittorrent: disabled 4.5 branch on buster due to gcc incompatibilities
- rtorrent: compiliation improvements and better LTO settings thanks to @stickz
- rtorrent: installation speed improvements thanks to @stickz
- php: will now set path in the pool config, avoiding the need to manually set path in ruTorrent configs
- readme: removed more feathub links

### Fixed
- rtx: revert to filemanager pinning on 4.0 rutorrent version
- rtx: better tag detection of your current installation
- rtx: ensure rutorrent directory is a git safe.dir
- rutorrent: better version matching, avoid beta releases now that 4.0 is stable
- rutorrent: botched scgi creation
- quota: fix rutorrent diskspace creation (use existing function rather than duplicate code)
- wireguard: finally found the pesky bug causing rt kernel to be installed in buster (should be generally more functional in buster now as well)
- box list: not showing package names

## [3.6.0]

## January 21, 2023

### Changed
 - Do not use git.io links for quick setup. Bespoke s5n.sh links have been setup for this
 - Stretch and Bionic have officially been EOL'd. The current commit will be retagged for eol-bionic and eol-stretch. Please update your OS to something that isn't 5+ years old
 - rtx now supports some rudimentary cli options for installing plugins and themes without the GUI
 - qBittorrent now supports version 4.5
 - Deluge 2.1 is supported
 - Node version has been bumped to version 18 LTS

### Fixed
 - qBittorrent now has some better error handling
 - Deluge Automat version has been pinned


## [3.5.3]

## October 15, 2022

### Changed
 - qbittorrent: installs now default to RC_1_2 libtorrent branch for 4.4.x (following upstream). You may choose to compile with RC_2_0 if you `export LIBTORRENT_VERSION=RC_2_0` before install.
 - panel: added proper log management/levels


### Fixed
 - fpm: fixed installation on stretch, bionic and buster
 - netdata: uninstall now exists (again)
 - mango: fixed dl links
 - calibre: libopengl0
 - nginx/php: add zip module
 - rutorrent: fix version sorting, install latest
 - rtx: fix version grepping for tag support in many plugins
 - rutorrent: un-pin filemanager plugin
 - deluge: don't chmod deluge.UpdateTracker.py
 - qbit: removed useless code
 - panel: fixed log spam of missing profiles (nginx, vsftp, quota, rclone, ffmpeg, etc)

## [3.5.2]

## September 2, 2022

### New
 - rtorrent: add user patch support

### Fixed

 - transmission: add support for nginx fancy index download endpoint
 - jellyfin: support new install settings/locations
 - wireguard: postdown script was adding the nat rule instead of deleting it

## [3.5.1]

## July 10, 2022

### Fixed
 - x2go: debian keychain quirk
 - prevent log clobbering from certain commands
 - rtx: DarkBetter and MaterialDesign themes are ruTorrent submodules now
 - jellyfin: fix apt dependency resolution

## [3.5.0]

### New
 - Ubuntu Jammy Support (22.04)
 - Add b to funding. Toss him some money.

### Updated
 - The Lounge will now use yarn for the install method. Existing installs will be swapped to the new method.
 - ruTorrent installs will no longer install club-quickbox theme by default. The theme needs work to be compatible with v4

### Fixed
 - Pull git repo updates as user owning repo (Ubuntu CVE fix)
 - Update the *arr nginx configs
 - apt-key is deprecated, use current best practices for pulling in keys
    - Existing keys won't be updated. You will only start to see noisy warnings starting in Jammy, so this will only potentially affect you if you dist-upgrade, but keys previously via apt-key will still work
 - hold rtorrent/qbittorrent packages when compiled
 - wireguard wasn't installing iptables even though it depends on it
 - emby upgrader qol fixes and suspiciously missing arm support
 - qbittorrent 4.4.3.1 update broke version matching because it was fuzzy, now it is not.

### Upstream issues
 - Jellyfin builds are known not to work under Jammy. This is not our fault. Track here for info on when this is resolved.
    - https://github.com/jellyfin/jellyfin/issues/7742

## [3.4.0]

### New
 - Readarr has finally left beta

### Fixed
 - rtorrent: optimize performance (thanks stickz!)
 - qbittorrent: fix git tagging for qttools compiles
 - bazarr: fix proxy setup bad sed

## [3.3.2]

## Feb 18, 2022

Hotfix release

### Fixed
 - radarr: properly setting host variable in the reverse proxy (todo: lidarr, etc)
 - flood: fixed an issue which was causing an unresolvable issue during `box update`
 - sabnzbd: bump pyenv version requirements
 - rutorrent(filemanager): pinned filemanager-share/media packages to match fm

## [3.3.1]

## Feb 13, 2022

Hotfix release

### Fixed
 - grep in check_installed function will now make a more reliable check. It was sometimes greedily matching the string "not-installed" causing apt_install to skip the package.
 - Pinned filemanager-rutorrent to last known working commit as the latest commit is broken and causing ruTorrent to not load.
 - Mango pushed another config change which caused the app to break.

## [3.3.0]

## Feb 12, 2022

Some good fixes in this release that have been some glaring issues for a little while now. Major improvements to the ruTorrent install-flow, enabling qbit 4.4 builds and fixing broken flood compiles.

Also, lots of first time contributors in this release. Thank you for your contributions!

### Updated
 - qBittorrent
   - qBittorrent now has support for version 4.4.*
     - These builds utilize libtorrent 2.0 and QT6
     - Thanks to @userdocs and their contributions to providing us a github workflow to produce the deb builds used in the new version for cmake/qt6 automagically
   - qBittorrent reverse proxy will now properly write the cookie path
 - ruTorrent
   - ruTorrent will now pin to the latest version tag on install. Master has become a bit unstable so this should provide a better experience for everybody. swizzin has generated some logic to keep installs rolling with the most recent tag.
   - `rtx` is now version aware when you install plugins will do its best to install a plugin from a matching version tag
   - pulled the autodl-plugin into our organization and applied the patches to make it work with ruTorrent 4
   - If you are still having version issues and plugin problems, please uninstall and reinstall ruTorrent -- we don't officially support upgrades, so a reinstallation would be the best way to resolve outstanding issues at this point. Be aware some settings/traffic data may be lost. I would encourage you to backup your ruTorrent folder (/srv/rutorrent) first if you value this data and would like to attempt to restore it.
 - rTorrent
   - Community members have provided patches to help fix some instabilities to rTorrent:
     - bencode dos vulnerabilities in rTorrent 0.9.6 (@static53)
     - fix a crash in rTorrent when xmlrpc receives invalid data (@stickz)
   - rTorrent has internally received some TLC and code updates as the rtorrent code is some of the first that was ever contributed to this repo
 - Flood
   - We now use jesec's fork and npm install this package globally. Existing users of flood will need to reinstall their package to receive updates moving forward. We no longer compile flood on a per-user basis. Regretfully some double authentication issues remain; however, I determined this to be the best solution since we have support for all the backends flood supports. If you take issue with the new layout, see the reasoning [here](https://github.com/swizzin/swizzin/pull/579#issuecomment-1030685911)
 - mango
   - updated the default config and push new config on mango upgrades (@rubysamurai)
 - mylar
   - cleaned up some issues preventing a clean experience on a fresh installation
 - `box`
   - The box management script has received some TLC in the form of refactoring
   - `apt_install` function will now do some checks and only inform you about the packages it is actually installing

### Internal/Development notes
 - New function `github_latest_version` in the utils functions
   - `github_latest_version mylar3/mylar3` queries the release page of the org/project and returns the latest version of a package. You can then use this version to generate your case statement to download stuff based on architecture.
 - Restructured patches to live in `sources/patches/appname`


## [3.2.0]

## January 1, 2022

Happy new year! Due to some recent, major bugs, swizzin is getting an update today to fix some issues with AutoDL and Deluge 1.3. Also a few new apps and some other fixes.

Enjoy!

### Added
 - Navidrome
 - Mylar
 - Debug functions

### Updated
  - Node to 16 LTS

### Fixed
 - Some bazarr variables were returning as null and creating chatter
 - Incorrect python version being used during `box chpasswd` with Deluge 1.3 installed
 - Branch used when installing 1.3-stable of Deluge
 - Calibre-web installer to update venv requirements on upgrade and remove the deprecated `-f` flag
 - Pinned ruTorrent to a known working commit to prevent a fatal error with outdated autodl
 - Nextcloud broke download links for older versions

## [3.1.1]

## October 14, 2021

### Added
 - `populate_var` function for swizdb toolkit

### Updated
 - Node version bump to 14 LTS.
   - We will no longer clobber your choices if you are running a newer node version than is required by swizzin packages

### Fixed
 - apt function `check_install` was sometimes improperly returning the installed status of dependencies

## [3.1.0]

## September 20, 2021

### Added
 - New app: Autobrr
   - A torrent client agnostic replacement for Autodl-irssi written in go.
   - Still in active development. The author was kind enough to contribute the entire flow to swizzin, which is why it has been included despite being in active development.
   - Consider not using it quite yet if you are afraid of potentially having to reinstall the application and reset-up your filters in the event an app upgrade requires a full database wipe. That said, the application currently does what it says on the box.
 - Checking out the `develop` branch will keep you on `develop` over future runs of `box update`

### Updated
 - Sonarr installations will now use the tarball method of install rather than the apt repo (fixes Bullseye "no repo found" for Sonarr)
 - Include arm64 in official support during install
 - nginx will now default to TLS1.3 and http/2 connections
 - made tests a bit less noisy
 - Offer to remove mysql database when removing nextcloud

### Fixed
 - Autodl grepping for gui/server ports could accidentally return the wrong port if your client was fully setup.
 - `/home/${user}/.config` will now be generated when creating/adding a user to prevent scenarios in which `~/.config` is created and owned by `root`
 - Parsing `--test` and `--env` arguments during setup
 - enable pre-allocation in qbittorrent by default (XFS users rejoice)
 - Calibre: `os_arch` command not found during upgrade
 - Filebrowser arm compatibility was broken on upgrades

## [3.0.0] was technically months ago edition

## August 16, 2021

### Added
 - develop branch
 - Styled echos (@flying-sausages)
   - We are working to make the installers more quiet and streamlined. If you notice anything odd or out of place, feel free to bring it up!
 - ARMv64 support
 - Radarr v3 (dotnet)
   - #diemono
 - Prowlarr (@bakerboy448)
 - Ombi v4 -- ombi v3 is no more
 - Airsonic (@flying-sausages)
 - Calibre, Content server and Calibre-web (@flying-sausages)
 - `sources/globals.sh` loads the most commonly used functions. Useful for writing your own scripts or debugging swizzin or reasons
 - Actually upgrade plex if you run `box upgrade plex` after the install installation of the update script
 - `box upgrade lounge`
 - `touch /etc/swizzin/.dev.lock` to prevent `box update` from forcing you to git head. Useful for troubleshooting or saying "stop updating my swizz"
 - Reboot required detection at the end of `setup.sh`
 - Unattended setup. Please see related docs for info on how to use (accepts arguments and env files)
 - cracklib is now mandatory when choosing an account password, unless you can read the docs
   - Please make sure you elevate to root properly `su -` is the correct command, not `su`. A note has been added to the readme.
 - Echo ports at the end of installers if nginx is not installed
 - bash completion (@userdocs)
 - `swizdb`: functions for a persistent storage of swizzin application-related config options
 - `box test` (mostly for dev QoL)

### Removed
 - Xenial support (stretch life support notice ~ June 2022)
   - Last commit supporting xenial lives at tag: xenial-eol. Please consider upgrading your server!
 - Sonarr v2 (old stable)
 - Couchpotato
 - Headphones
 - Subsonic
 - Revert: Add Komga -- it's probably not coming back

### Updated
 - Libtorrent static libraries: any version of qBittorrent can be installed with any version of Deluge.
   - Deluge and qBittorrent now use static libraries built directly into the apps themselves. This allows them to be version agnostic which will be important for retaining compatibility with upcoming qBittorrent versions while maintaining compatibility with the slower pace of Deluge development.
   - Libtorrent will accept a patch at `/root/libtorrent-${libtorrent_branch}.patch` if you would like to change the settings of libtorrent before compilation
      - During upgrades Deluge and qBittorrent will ask to continue to use the existing version of libtorrent if it deems the current version acceptable for the requested change
   - Bullseye will likely be the last OS supporting Deluge 1.3.15 as steps will not be taken to maintain python2 compatibility if/when distros purge python2 packages
 - Jellyfin: Use apt-get to install the jellyfin packages from the officially maintained repositories
 - Quick start: Made the quick-start command shorter and more memorable. Added the `source` to help prevent `box` post-install confusion.
 - Librespeed: update nginx config
 - Refined global depends (added things like `jq`)
 - Some usernames cannot be used when adding a user
 - pip2 is install from getpip if using bullseye or focal
 - Websocket support for Mango
 - rar/unrar install function
 - update sabnzbd:
   - Support 3.2.0
   - Update python version requirements
   - Pre-write config template to prevent infinite `sleep`
 - Update backports management
 - Pin nextcloud to v20 on Bionic
 - Code quality cleanups
 - Allow subdirectories in `/etc/nginx/apps`
 - Removed ungraceful ExecStop command for `deluged`
 - \*arr scripts are becoming more uniform
 - Ensure swizzin directory perms stay correct between updates
 - Moved to opt:
   - Lounge
   - sabnzbd
 - Add config purging to ombi
 - Use upstream removal script for netdata
 - Add equivalent of apt-get install --only-upgrade to `apt_install`
 - Moved unzip to global depends

### Fixed
 - qBittorrent depends were getting a bit too heavy. All deps are installed without use of recommends for qBittorrent and qt-related libraries.
   - ***FOCAL ERRATA:*** By default, focal recommended to install an entire x server, mesa, gnome3 and a display manager, gdm, simply for requesting two qt development packages. If you find your server "crashing" or stop responding, it's probably suspending due to power management provided by `gdm`. Gnome 3 is an entire desktop package and the entire x11 server along with gnome3 and gdm can be safely purged if you run a headless server. If you installed gnome or a gui on purpose, you know who you are.
   - It does not appear Debian has ever had this issue.
 - Fixed an issue with nginx + remote torrent adder extension & php
 - Lots of bug fixes all throughout qbit and deluge scripts during rewrite
 - Refine panel (`swizzin`) user permissions and abilities
 - Circumstances in which transmission did not install nginx proxy (all of them)
 - Cat and mouse with python2/pip2 and focal
 - `box upgrade curl` broke a couple times but we fixed it (it's been a long time since we posted a changelog...)
 - jellyfin:
   - cache and metadata paths
   - nginx proxy ip
 - fixed an issue with pyload and setuptools>45 (aka python3 only setuptools)
 - qBittorrent: made the systemd service more graceful
 - Emby and JF cannot be installed side by side, so you will be prevented of this scenario.
 - organizr v21 fixes
 - various pyenv fixes
 - fixed ~/.config permissions to ensure the user always owns this
 - fpm compilation in focal
 - typo in jackett updater script that was causing it to fire unconditionally
 - stretch-related pip maintenance
 - typos in various echos
 - Hotfix jellyfin baseurl and bind ip settings during setup
 - Basic auth was protecting emby for some reason
 - Ensure sonarr is using the correct branch when running its nginx config
 - Fix sonarr timeout when waiting for heartbeat
 - boost mirror died, updated main and added a backup
 - rtorrent mirror died
   - recreated approximate patch-set of the tarball shipped from rtorrent.net for 0.9.6 and patched rtorrent for bullseye
 - ruTorrent: Ensure /srv is created, get rid of cds, remove cloudscraper and python dep
 - Don't spam syslogs with trasmission chatter
 - python2 virtualenv installation of focal/bullseye
 - ensure users can read their own wireguard configs
 - set Let's Encrypt as the default certificate authority (acme.sh now defaults to zerossl)
 - fixed bazarr config for sonarrv3
 - Fixed a few erroneous paths in lounge scripts
 - Fixed a scenario which would cause `box upgrade sabnzbd` to fail
 - bad service name in resilio sync updater
 - kill `box chpasswd` if user does not exist
 - bazarr deployment method has been moved to github releases due to compiled translations

### GitHub Meta
 - Updated issue template that we hope is easier to fill out
 - No longer auto closing issues

### Developer Meta
 - PR Template
 - Use conventional commits to explain changes
 - Utilize CI to make PRs easier
 - Contributing guidelines updated
 - Code is linted for formatting
   - We format with spaces. I can't help if spaces make you feel some kinda way.
 - Editorconfig and workspace preferences for development
 - vscode snippets to make life easier for repetitive functions
 - Recommended extensions to ensure your code is formatted properly

## [2.6.0]

## October 8, 2020

### Added
- Sonarr v3. Rejoice!
- A couple new global depends (`box update` to get these)
- `apt_install` now accepts `--no-recommends` as a parameter

### Fixed
- qBittorrent was going a little *too* happy when installing depends. qBit will not install recommended pacakges anymore when building.
  - For folks running qbit already, three packages were identified as starting unnecessary services. The following packages are safe to stop their services and/or remove them as well if you had them installed through the qBit build pipeline. ***PLEASE DOUBLE CHECK THESE YOURSELF AND IF IN DOUBT DISABLE SERVICES BEFORE REMOVING THEM!!!!***
    - avahi-daemon (Bonjour, aka, LAN Device Discovery)
    - wpasupplicant (Used for configuring wifi access points)
    - modemmanager (Used for configuring modems)
- Fixed qBit password changing with `chpasswd`
- Fixed force reannounce in the libtorrent 1.2 python binding
- Transmission was improperly setting RPC port when adding multiple users
- Fixed transmission watch directory creation
- Wireguard will now output some debug info in the event of a `modprobe` failure
- Ported python helper scripts to python3
- Jackett complete removal
- Specify `python2.7` as `python` and `python2` are not guaranteed to work under Ubuntu Focal Fossa
- Usernames identified as causing conflicts have been blocked during setup. (i.e. `swizzin` and `admin`)

## [2.5.1]

## September 25, 2020

This is a maintenance release for bugs discovered within the past few days

### Fixed
- Added a check for whether or not the new `apt_install` function is correctly sourced during updates. The updater will prompt you to restart if needed.
  - This is because apt functions are now sourced in `box` rather than individual scripts. When running the update for the first time, box is using the outdated version which doesn't source `apt`. `apt` is correctly sourced on the next run.
- Ensure Deluge and qBittorrent have nginx upstreams configured correctly when adding a new user. Deluge was a regression, qBittorrent was an oversight
- Apt keys are now appropriately imported when installing x2go (apt function regression)
- Removed `--skip-update` flag from apt function (it was made redundant)
- Fixed the `skip_libtorrent_rasterbar` function for Deluge 1.3.* users
- Various update script fixes and improvements (less apt spam, less random app restarts)
- ruTorrent installer has been restructured to do less work when adding a new user
- Wireguard fixes and improvements:
  - Buster will now use backports. Stretch still uses unstable with adjusted pin priority.
  - Improved default interface recognition
  - Fixed non-default interface selection showing only one interface
  - Install wireguard with recommended packages to ensure kernel headers are also installed (required for dkms builds)
- rclone will now use `--allow-other` by default
- rclone removal is now a bit more complete (will leave rclone config though)

## [2.5.0]

## September 22, 2020

Lots has happened in the past few months, thus the relatively arbitrary 4 minor version jump.

As a point of business, both myself and flying-sausage are now accepting donations for the project through github sponsors. Please do consider donating to either of us as your contributions help us stay motivated to keep bringing you new features and work on maintaining the project.

[liaralabs](https://github.com/sponsors/liaralabs)
[flying-sausages](https://github.com/sponsors/flying-sausages)

### Meta (Repo) Changes
- [Discussions](https://github.com/liaralabs/swizzin/discussions) have been enabled! Please use this area instead of Issues for general project related chat and help. Otherwise, we can be found in Discord
- Issue links have been reworked to prevent folks from opening tickets without the bug report template
- Issues will be automatically closed if they are stale or do not follow the template.
- README badges. Fancy!
- Codefactor and Codacy support to help keep our repository well-coded.
- flying-sausages has been hard at work to bring you things like the [Contributing Guidelines](https://github.com/liaralabs/swizzin/blob/master/CONTRIBUTING.md). If you are interesting in creating a pull request, please make sure you read these so your work is in line with the rest of the repository

### Added
- Transmission
- Webmin
- qBittorrent
- Organizr
- Mango
- DuckDNS
- Libtorrent will now run some checks to see if you can skip compiling libtorrent when upgrading/installing Deluge or qBittorrent. You can force a skip of the libtorrent compile by using `export SKIP_LT=True` before running a script which calls the libtorrent functions (Deluge/qBittorrent)
- Libtorrent can be patched during compile (e.g. settings pack). Just make sure the file `/root/libtorrent.patch` is present and it will be applied during libtorrent compiles.
- NZBHydra2 and an automated migration assistant. (`box upgrade nzbhydra`)
- Many new functions have been added for utility and apt purposes. This only concerns folks who intend to write contributions to the project. Mostly `apt` and `utils`


### Updated
- SABnzbd now has an upgrade script and will install `sabyenc` with pip
- Python applications have been moved from home directories to `/opt`. The majority of python packages now rely on virtual environments so that their packaging does not affect your system. Virtual environments are typically found at `/opt/.venv`.
- `setdisk` (the quota setting tool) has been rewritten
- `box` won't keep changing permissions on the swizzin repo now, so `box update` will be quieter
- `letsencrypt` will now run some checks for supported tlds when using the CloudFlare option
- `letsnecrypt` will not automatically stop/start nginx when certs are issued in standalone mode (i.e. not the default domain)
- Setup now is a bit more explicit about master user creation, whiptail dialogs are a bit bigger
- vsftpd and ZNC let's encrypt hooks are now smarter and more resilient
- Tautulli now uses Python3
- SickChill now uses Python3
- Wireguard is now multi-user friendly
- XMLRPC has been pinned to a stable version for rTorrent stability
- Filebrowser now has an upgrade mechanism. `box upgrade filebrowser`
- setup will error and quit if for any reason the initial adduser or password creation fails
- rclone install script is now actually useful
- ZNC PPA for Focal

### Removed
- Changes to `/etc/skel` have been removed. Your skel is safe now.
- NZBHydra 1 has been deprecated.

### Fixed
- Link the fancyindex module directly if it doesn't exist in the nginx directory
- Fix bazarr working directory on updates
- Ensure Deluge-web files are removed with Deluge
- Python2 virtualenv functions on Focal
- Don't attempt to downoad mono 5.18 on Focal (new version in focal repos)
- php restart uses the detected version rather than whatever was defined in your nginx conf
- irssi/autodl was not properly being destroyed if a user was deleted
- Remove screen-related directories when removing a user
- deluge-web.lock is now properly created during install
- rTorrent logging during upgrade actions
- SABnzbd 3.0.* is incompatible with feedparser 6.0.0
- Quassel core installs on Buster
- Ensure held packages are changed if we want to make changes to them
- Deluge install would mess up permissions on the `~/torrents` directory if the installer created that directory.
- Deluge install now adds users to the `www-data` group which fixes web access if rTorrent wasn't installed.
- Jellyfin repo location was changed
- Bazarr pip install was causing issues
- Lidarr now installs libchromafp
- vsftpd didn't have a remove script
- Bazarr logging would clobber the log file
- An issue with the order of operations in x2go install

## [2.1.0]

## April 28, 2020

This is a **massive** release! Over 100 files have been touched and updated with new standards and new ways of handling things like python packages. Special thanks to [@flying-sausages](https://github.com/flying-sausages) for all their help in getting this release ready and offering help with code review.

### Added
- Support for Ubuntu 20.04. This includes marginal python2 support and support for Deluge 1.3.15. Please be advised this may be the last LTS release which supports 1.3.15.
- Jellyfin media server ([@userdocs](https://github.com/userdocs))
- Librespeed speedtest page for your server ([@hwcltjn](https://github.com/hwcltjn))
- New functions for python2 virtual environments, PHP version management ([@flying-sausages](https://github.com/flying-sausages)) and a general place for repeated utils.
- pyenv has been added to add support for python versions which aren't natively supported by the OS
- pyLoad will now automatically configure itself, removing the need for user setup
- `box upgrade curl` will compile the latest version of curl on your server to help combat the curl bug present in Debian Buster.
- sabnzbd now has an upgrade script: `box upgrade sabnzbd`

### Updated
- Most python applications will now utilize a virtual environment in the master user's home directory
- Applications which support Python3 have been upgraded to use it.
- `service` commands have been removed in favour of `systemctl` to create a standard of service management
- `nginx-extras` will no longer be installed. `nginx-full` + the fancy index modules is enough and requires less packages (`extras` modules that are unused were causing new bugs in focal)

### Removed
- Support for Debian Jessie has been officially removed
- The CSF package has been removed. You may still remove the package with `box remove csf` but you can no longer install it.
- python-pip is not a global depend and has been removed from the initial setup

### Fixed
- Version 3.7.7 was accidentally hard-coded into the pyenv virtualenv function
- Lounge lockfile was incorrectly named
- `setfacl` was incorrectly called as `setacl`
- Update scripts should not start services if they were left in a disabled/stopped state
- An issue in the panel update script was resetting custom profiles, this has been fixed.
- `box update` now updates the panel again

## [2.0.0]

### March 30,2020

### Added
- swizzin no longer uses the quickbox_dashboard for system and service information. Introducing a new in-house panel for swizzin by swizzin with <3.

### Updated
- bazarr will now use python3

### Removed
- quickbox_dashboard has been permanently removed.

### Fixed
- GitHub API changed the output of some of their commands. Autodl was having some issues as a result, but the API change has been worked around.
- Some services which were stopped by the user were restarted erroneously during `box update`
- Deluge 1.3 installs will no longer utilize the `-dev` tag
- Ensure rapidleech sets group permissions for www-data
- Ensure rapidleech nginx conf is actually removed
- SickGear had some install issues
- Libtorrent lock was not properly detected in deluge installation


## [1.7.0]

### February 3, 2020

### Added
- xmr-stak has been deprecated and xmrig has been added in its place. The next time you run `box update`, the script will force an upgrade as long as the `/install/.xmr-stak.lock` continues to exist

### Fixed
- acme.sh (the let's encrypt backend) recently added some checks which could make using the let's encrypt script impossible if calling it by sudo. All acme.sh commands are now "forced" to bypass this.
- Some users have connection issues with certain clients, over SSL. This change should help fix that.
- Fixed a permission issue on new Jackett installations that was causing configuration parameters to not be saved and persist across restarts.
- Removed duplicate proxy headers for Jackett nginx config
- Fixed an issue with jackett failing to automatically update properly.
- Tautulli's internal updater was broken, it is now fixed.
- Update nextcloud nginx configuration for CVE-2019-11043
- Radarr permissions on `~/.config/Radarr` were a bit too permissive.
- Ensure user belongs to emby group.
- A few uninstall packages were leaving crumbs.
- Various `quota` package issues (#239)
- Bazarr package was slightly (mostly) broken
- Mono update logic
- Plex claim token wasn't quite claiming properly

### Changed
- ZNC will search for a backports/PPA version before using the main repo.
- Panel `sudo` commands will no longer log output to `/var/log/auth.log`
- Added the AdoptOpenJDK repo to ensure buster supports Java 8 for subsonic.
- Emby scripts will utilize github for all actions now

## [1.6.0]

### September 2, 2019

### Added

- Support for Deluge v2 for all OS except Debian Jessie
- "Repo" install option for rTorrent
- Option to claim plex server during installation

### Changed

- Nodejs will now install version 10 LTS

### Fixed

- Sonarr apt repo signing key
- npm installation

## [1.5.1]

### August 2, 2019

### Changed
- Refactored code to remove useless cats
- Disable automatic updates for Jackett due to broken updater (for now)

### Fixed
- Changed SSL function password name to prevent variable clobbering on first setups
- Disable lightdm to prevent circumstances where servers might suspend after installing x2go

## [1.5.0]

### July 23, 2019

### Added

- Documentation :boom: Please visit https://swizzin.ltd/docs. The wiki has been deprecated. Pull requests on the docs are welcome at https://github.com/liaralabs/docs.swizzin.ltd. Merge requests will automatically rebuild.
- Support for Debian 10 (may still be bugs)
- Support for PHP7.3
- Bug report templates. Please use these for creating descriptive bug reports the first time, every time.
- Spanish language support for panel

#### Package Additions:

- Filebrowser 2 (thanks to userdocs)
- Bazarr
- Lidarr
- rTorrent 0.9.8 enabled

### Changed

- Many long-winded and re-used functions have been branched to separate function files for ease of future updates. Update the code in one place rather than 3. (eg. mono, rtorrent, deluge)
- Debian 10 did not ship with checkinstall, thus a new package mangaement application has been pulled in: `fpm`
- Split libtorrent compile function from deluge to prep further applications requiring libtorrent.
- Migrated jackett to non-mono version.
  - Beware, known issue: https://github.com/Jackett/Jackett/issues/5208
- Update `ip` variable for `iproute2` version 5 compatibility (for use with xanmod custom kernels)
- Update mono snapshot to 5.18. Less memory leaks! :tada:
- Nextcloud version support has been limited to v15 for operating systems which will not upgrade beyond PHP7.0, as nextcloud has dropped support for 7.0 in its latest versions.
- SickRage is now SickChill
- Update sabnzbd to stable branch (khnielsen)
- Update ruTorrent script for new plugin depends
- rTorrent builds other than feature-bind have been re-enabled for all supported operating systems due to instability in `feature-bind`
- Lounge script has been updated for v3 features
- Plexpy is now Tautulli (I still can't spell that)

### Fixed

- Permissions on the `/etc/nginx/ssl` directory were global readable. This has been resolved.
- Longstanding typo in Jessie for adding the dotdeb php repo key
- Stuck jackett install :tada:
- Added checks to `box adduser` and `box deluser` to prevent clobbering and potential data loss issues.
- Removing flood will no longer remove ruTorrent (oops!)
- xmr-stak build script for new PoW algorithms
- systemd nofiles limit was too low
- Emby install location
- GPG key add for x2go on Debian
- sabnzbd dependency issues during install
- Stray exit 0 in update scripts was causing the update process to terminate early.

## [1.4.0]

### November 15, 2018

### Added

- Wireguard VPN package. Rejoice!
- VSFTPD and ZNC will now use your Let's Encrypt certificate. (d2dyno)

### Changed

- Simplified the rclone install script. (d2dyno)
- Plexpy is not Tautulli. (ooohhh)
- deluge-console will now be installed if choosing a "repo" install. (quarreldazzle)
- Ubuntu installer will now enable universe/multiverse repos
- xmlrpc now uses the advanced version to fix message flooding in the rtorrent gui (kennydeckers)
- Mono will use snapshot v5.8 to prevent issues arising from new versions (\#fuckmono)


### Fixed

- Fixed xmr-stak to use the new Monero PoW algorithm
- Radarr archive names changed slightly, fixed to ensure they still unarchive proper
- Fixed Ombi not starting
- Libtorrent sometimes failed to create a .deb file during compile (quarreldazzle)
- Emby URL structures to prevent install errors (kennydeckers)
- Jackett issues due to their new webserver implementation
- quota.lock wasn't created during install sometimes
- Make /opt if not existing
- `box deluser` will forcefully kill processes of users who are being deleted
- Headphones reverse proxy

### Removed

- clean_log function was useless

## [1.3.0]

### April 27, 2018

### Added

- Support for Ubuntu 18.04 (Bionic Beaver). Compatibility has not been thoroughly tested; however popular apps (rtorrent, nginx, deluge, mono-based, sickrage, etc) have been tested and should be working. Please report any issue you may have.
- Upgrades from 16.04 to 18.04 should in theory be possible. The biggest change at this time is the transfer to php7.2 from php7.0. The update script accounts for this, but it might not be perfect!

### Removed

- Support for EOL Ubuntu 17.04.

### Changed

- Mono will now utilize the 4.8.1 snapshot for all mono-based applications. This will hopefully prevent breakage due to bleeding edge mono updates and reduce frequency of updates. It became clear that there were some issues in general with Debian Jessie and these compatiblity issues should now be fixed as well.
- RPC mount (/{username}) will now be configured for Flood as well, even if ruTorrent is not installed (Compatibility for Sonarr/Radarr)
- Updated the xmr-stak script to account for the PoW changes from the recent hard fork.
- Added env_keep home for Ubuntu installs to negate the need to use `sudo -H` to reset your home folder to root every time.
- swizzin custom path reverted back to being set in .bashrc as .profile was causing issues for the majority
- btsync now runs as master user to prevent permission issues

### Fixed

- Only run ruTorrent plugin initialization on first install
- Ombi install/upgrade issues (upgrade to v3 should be soon)
- Update headphones PID path to prevent permission errors after reboot
- Emby repository issues under Ubuntu
- Removed some unneeded commands in rTorrent that might throw (ignorable) errors
- Panel update script should now respect your diskspace widget settings (home or root)
- Panel update script should now respect your custom.menu.php
- Small issue with the shellinabox systemd script
- Ensure ruTorrent plugins are properly initialized during rtorrent start
- Cleaned up a few straggling files that might've been left behind when deleting a user
- Fixed an issue where deluge configs for nginx weren't being generated for sub-users
- Fix an issue where php files in rtorrent/deluge download folders were being returned as a 404 -- this fix allows them to be served directly as downloads (php will not be executed in these folders as it is a security issue)

## [1.2.0]

### March 3rd 2018

### Added

- `rtx` or `box rtx` command for ruTorrent extras management like themes and plugins. The interface should feel similar to the installer/traditional box interface as it basically reuses the same code ;) Also added a few new plugins not currently included (fileshare, pausewebui, etc) that can be installed post-setup.

### Changed

- rTorrent will now use unix sockets rather than TCP sockets. While the TCP implementation was secured properly to prevent external access, there was still an issue of trust for local users (any user could access a TCP socket and execute arbitrary commands). This allows a finer grain of control for permissions and is ultimately the more secure/better way to implement the RPC layer.
- Some under the hood improvements for box add/remove user functions
- Added bold-red post install info to help people better understand that box will not function unless you `source /root/.profile`
- Cleaned up some old references to xmr-stak-cpu in the xmr-stak script
- Removed some unused permissions

### Fixed

- npm permissions for global installs
- Ensure all ruTorrent nginx confs are removed if ruTorrent is removed.
- systemd execstart for nzbget to be compatible with older versions of systemd (Ubuntu 16.04)
- Ensure .master.info is rewritten with current password info if master user password is changed with `box`
- Netdata appstatus in panel
- Let's Encrypt installer was overwritting the default config certificates even when told not to.
- Nextcloud compatibilty for Debian Jessie
- Ensure home folders are not readable for "Others"
- Ensure user's lounge accounts are also removed during `deluser`

## [1.1.1]

### January 21st, 2018

### Changed

- Nginx reverse proxies will now default to the $host header rather than $proxy_host
- Don't use apt in scripted scenarios, use apt-get

### Fixed

- Ubuntu 17.10 compatibilty for Emby Media Server, Plex Media Server and NextCloud
  - NOTE: Plex's apt repository is technically not compliant with the new version of Ubuntu and thus you **will** see warnings on Ubuntu 17.10 each time you `apt update`. This is not in my control. I suggest you comment out the repository in `/etc/apt/sources.list.d/plexmediaserver.list` and `box upgrade plex` to use the update script to avoid warnings.
- Better sed matching for potential changes in the fancyindex naming
- Updated depends in various packages to improve stand-alone functionality

## [1.1.1]

###January 10th, 2018

### Fixed

- Full compatibility for php7.1 (Ubuntu 17.10)
  - Ubuntu 17.10+ now defaults to php7.1. The installer will now attempt to detect which php version you are running and compensate as needed.
  - There is now an update nginx script (run with `box update` that will future-proof your installs by installing the appropriate metapackages (php-fpm vs php7.0-fpm) and  update your nginx configs to use php7.1 (if needed), so that if/when you update Ubuntu 16.04 to the next LTS version in a few months, you'll be covered! After running dist-upgrade, simply run the `box update` or `box upgrade nginx` command to reconfigure your confs.

### Changed

- rTorrent installs will now default to the "feature-bind" branch (git development version) if you are using Debian 9 or Ubuntu 17.10+. If issues arise, I may re-enable the patch route; however at the moment no patches are needed to compile rTorrent on Stretch or Artful. Additionally, feature-bind has been enabled on older branches (Ubuntu 16/Debian 8) as well.
  - PLEASE NOTE: rTorrent has deprecated certain RPC calls in the new version. If you use filebot a post-processing script with rTorrent, rTorrent may fail to start because your configuration holds deprecated values. Please see [here](https://www.filebot.net/forums/viewtopic.php?f=4&t=4765) for info about updating your post-process command.

## [1.1.0]

### December 28th, 2017

### Added

- [xmr-stak](https://github.com/fireice-uk/xmr-stak) xmr-stak-cpu has been deprecated. New dev fee minimum is 1.0. If you find this fee appaling, compile xmr-stak yourself and consider donating to the xmr-stak project.
- [The Lounge](https://thelounge.github.io/) - An IRC web client
- [nzbget](https://nzbget.net) - The most efficient usenet downloader (their words, not mine)
- [SickGear](https://github.com/SickGear/SickGear) - An alternative fork of SickRage/pyMedusa
- Standalone mode for Let's Encrypt -- run the installer as many times as you like
- grsec kernel removal to the initial setup and by `box rmgrsec` in the event you have an ovh server and would like to remove it (recommended for panel and xmr-stak)

### Changed

- autodl2.cfg has been deprecated in the autodl package, removed dependency upon this file.
- Fancyindex updated with a light and dark theme. Default to dark
- A few things in the way the panel handled nzbget/sickgear and added The Lounge
- rtorrent ExecStop method in systemd is now slightly more graceful than killall

### Fixed

- Certain cases where lib-fcgi might not have gotten installed
- An autodl update caused button overflow to the club-QuickBox theme which broke the filters tab
- New users weren't displaying passwords if automatically generated
- Jackett is no longer finicky about the trailing slash in its URI (/jackett)
- Certain conditional error logic might not have exited a script when it should have (e.g. Let's Encrypt)
- New users didn't have permission to manipulate their flood service with systemctl
- Bugs seemed to have wormed their way into the SickRage reverse proxy. This is fixed.

### Removed

- xmr-stak-cpu install script. The remove script has been left so that you may remove it before upgrading to xmr-stak

## [1.0.1]

### December 9th, 2017

### Added

- Update sub-scripts to fix errors that may be present in existing installs. Will take two runs of `box update` to run for the first time.
- Support for Ubuntu 17.10

### Fixed

- Updated dependencies for a few packages to prevent installation errors during minimal installs
- Fixed an issue in the QuickBox dashboard that prevented installed applications from appearing the service manager
- Sudo permissions sub-users (to restart rtorrent, chpasswd and the like)
- PID permission issues in pyLoad


## [1.0 Stable]

### November 18th, 2017

### Changed
- Flood now requires node-gyp to build
- ruTorrent now ships with a spectrogram plugin. sox is now installed as a dependency for ruTorrent

### Fixed
- `box chpasswd {user}` wasn't printing the password if it was generated randomly
- Certain fringe ruTorrent installs might not have a required dependency for geo-ip resolution

### November 13th, 2017

### Added
- ruTorrent now ships with a spectrogram plugin for analyzing audio files. Thus, installer now installs sox and applies the correct config for binary location

### Changed
- Default proxy addresses to 127.0.0.1 to avoid DNS resolution errors for localhost
- Fixed flood installer for new build steps
- `box help` is now a bit more helpful

### Fixed
- Subsonic install/reverse proxy issues
- pyLoad install and configuration should now run properly
- Fringe scenarios in which quotas might not apply fstab edits correctly
- rtorrent download folder permissions for subusers
- libfcgi binary wasn't being installed on Debian 9 and newer Ubuntu versions
- `box upgrade plex` -- this command should not be run as root

## [1.0.0 Pre-Stable]

### October 9th, 2017

### Added
- php7.0-mbstring was missing from the nginx installer. This may have caused php errors in ruTorrent under rare circumstances.

### Changed
- Refactored keyserver calls for mono, sonarr and sabnzbd-extras repositories
- Removed python-software-properties in favour of allowing it to be marked for installation automatically with software-properties-common

### Fixed
- Certain do or die commands were missing parenthesis causing the exit to trigger unconditionally. These have been fixed.
- Removed reference to removed function _ruconf in scripts/install/rtorrent.sh
- `box panel fix-disk root/home` will now function properly again (the refactor of quickbox_dashboard left it non-functional)
- Quota installer may have failed due to the installer's inability to match a pattern. Pattern has now been expanded to include tab characters and should fix any issues.

### September 29th, 2017

### Changed
- Disabled HSTS in nginx SSL params. [Why?](https://github.com/liaralabs/swizzin/commit/5f9af8d3dea9ebd06fa072c322f8fa7b54b431b2)
- Moved swizzin PATH variables from bashrc to profile
- Moved panel installation script to nginx directory and left a wrapper in its place
- `box update` will now update the panel as well. In the event that `git reset HEAD --hard` fails to reset the panel repo to a pullable state, a backup and restore function will run.

### Fixed
- Updated Plex repository location
- Flood script cleanup
- box chpasswd was using an incorrect variable to insert the password into deluge-web hostlists
- rTorrent removal script had a syntax error
- Added a github mirror for xmlrpc-c in the event that SourceForge goes down for an extended period again
- Cleaned up the new GUIs function in the installer to ensure that the autodl plugin for ruTorrent installs properly if it should be installed
- Panel: lang_de script attempted to cat its config into the wrong file.
- Other minor fixes

## [1.0.0-RC2]

### September 21st, 2017

### Added
- Flood is now available!
  - If you have nginx installed, you can access it from the web at /flood. Otherwise, flood port will be printed upon install. Please note, SSL is not currently configured for non-proxied configurations. If you need SSL without nginx, you will have to configure it yourself.
  - Flood has a complimentary upgrade script. `box upgrade flood`
  - Please note that there are currently some bugs when using both Flood's authentication and nginx basic authentication. You might need to complete nginx authentication a couple times. Flood authentication will be disabled once the option exists. Until then there is no fix.
- box now has an upgrade function to run scripts in the scripts/upgrade directory
  - Current scripts: deluge, flood, nginx, ombi, plex, rtorrent, rutorrent
- Logoff plugin for ruTorrent

### Changed
- ruTorrent has been decoupled from the rTorrent installation. (run `box upgrade rutorrent` or `touch /install/.rutorrent.lock` if you already have ruTorrent installed.)
  - If you need ruTorrent please be sure to check both nginx and ruTorrent during the initial installation. A web interface will *NOT* be installed by default.
- rTorrent uninstall will now purge *ALL* related packages (ruTorrent and Flood). Be careful!
- Quickbox Dashboard has been rebased with the latest changes
- Made error for usernames with capital letters more noticeable.

### Fixed
- Let's encrypt script now checks for nginx before running
- Master user is now given sudo permission in setup.sh not install/rtorrent.sh (oops!)
- Upstreams in /etc/nginx/conf.d were not being removed if extra users were deleted
- Fixed a bad else statement in xmr-stak-cpu installer

### September 13th, 2017

### Added
- Dynamic Deluge reverse proxies (/deluge)
- Dynamic Deluge and rTorrent download directories for nginx (/rtorrent.downloads & /deluge.downloads)
- Upgrade scripts (these are not tied into box yet. Please run them manually at this time)
  - nginx (resets configurations to swizzin defaults)
  - rtorrent (recompile and change version if wanted; refresh depends)
  - deluge (recompile and change version if wanted)
  - plex ([updateplex](https://github.com/mrworf/plexupdate) by mrworf)
  - ombi
- Compile mktorrent from source for -s flag (19c823362fb69743a5b6178fecbedffb781ace74)
- Add panel fix-disk to box `box panel fix-disk` (for root or home disk widget) (c45f9ae6a269b3a97d9511bca74ac0cea9fab691)

### Changed
- Removed package management from the quickbox panel. Please use box for everything.
- irssi systemd ExecStop method gentler (73f2ca8c19f083e692efef71a0eae69b395dda0b)
- Package sources for ZNC (1fa52d8c3c809fa00527b0760ecea0b8bf40a748)
- Move stop/start functions in nginx configuration scripts to inside the script to support stand-alone install (for example, if you chose to install nginx after your initial install) (4d92eea4443e4d3f84f47e8df71bdc1a582ec27f)
- Under-the-hood improvements for box (475aadadd71d8ab4990607e4493e40ffbbe10423)
- Current subsonic version is now determined automatically (6be077e7fec1b62516086a1fe546a2d9595e8152)

### Fixed
- Overzealous sed function in nzbHydra (9b9635a1083333ec55bd867c185445c172ff6a59)
- box adduser will no longer ask for the rtorrent version when adding a user (98502de5a6e5f0a833729e84e419ebda7f943834)
- Lots of other bugs

## [1.0.0-RC1]

### Added
- pyMedusa package
- netdata package
- shellinabox package
- xmr-stak-cpu package (monero miner or dev donation method)
- php-fpm-cli to allow functions like clearing opcache without needing to disconnect current web sessions

### Changed
- ZNC now uses systemd
- Deluge-web will now automatically connect to the default daemon (you will still need to connect the first time)
- vsftpd intial config (3af310d4d73301a0c896610a412cbcc2adf5ad4c)

### Fixed
- Fix for providers who ship noexec on temp (Leaseweb)
- Ensure scripts which use PPAs install software-properties-common before attempting to add
- Add php directive to ruTorrent to ensure plugins like httprpc are actually functioning for their intended usage (6e4f9c8c697efc838928ba4d0d45dbe9d705659d)
- Nextcloud is functional
- quota installer is more useful
- proxy_redirect will no longer attempt to redirect to localhost
- prevent nested while loops creating infinite loops
- emby install issues
