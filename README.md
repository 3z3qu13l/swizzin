![swizzin](http://i.imgur.com/JZlDKP1.png)

[![Release](https://img.shields.io/github/v/release/3z3qu13l/swizzin)](https://github.com/3z3qu13l/swizzin/releases/latest) ![GitHub](https://img.shields.io/github/license/3z3qu13l/swizzin) ![GitHub commit activity](https://img.shields.io/github/commit-activity/m/3z3qu13l/swizzin) ![GitHub code size in bytes](https://img.shields.io/github/languages/code-size/3z3qu13l/swizzin)

# 4.1.0

[release notes](https://github.com/3z3qu13l/swizzin/releases/latest) \| [changelog](CHANGELOG.md) \| [app catalog](https://github.com/3z3qu13l/swizzin/wiki/App-catalog) \| [upstream docs](https://swizzin.ltd/getting-started)

For this fork, report bugs and ask for apps or features in its [GitHub issues](https://github.com/3z3qu13l/swizzin/issues). Upstream swizzin's Discord and discussions support upstream swizzin only.

## About this fork

This is [3z3qu13l/swizzin](https://github.com/3z3qu13l/swizzin), a fork of [swizzin/swizzin](https://github.com/swizzin/swizzin) 3.15.0. Changes are made and reviewed here, nothing is pushed upstream. The [4.0.0 release notes](https://github.com/3z3qu13l/swizzin/releases/tag/v4.0.0) sum up what its first release changed, the [latest ones](https://github.com/3z3qu13l/swizzin/releases/latest) what came since, and the [changelog](CHANGELOG.md) has every detail. Compared to upstream:

-   **swizdash replaces the swizzin panel**: a web dashboard from [3z3qu13l/swizzin-dashboard](https://github.com/3z3qu13l/swizzin-dashboard) where every user logs in with their own password (see [swizdash, the web dashboard](#swizdash-the-web-dashboard)).
-   **Security**: apps that let the first visitor create the admin, or answered without a login, get the master's login at install, and `box chpasswd` keeps it in sync. Other local accounts can no longer use another user's apps on 127.0.0.1, see passwords in the process list, or make root write through a link in their home.
-   **Who gets what**: the torrent clients, ruTorrent, Flood, qui, autobrr and WireGuard run once per user; every other app serves the master only. The [app catalog](https://github.com/3z3qu13l/swizzin/wiki/App-catalog) says it for each app.
-   **New apps**: Decluttarr, Dispatcharr, Gotify, Listenarr, Maintainerr, Notifiarr, Requestrr, Seerr, Sportarr, Superstation IPTV, Tailscale, transfer.sh and Uptime Kuma.
-   **Versions**: rTorrent / libtorrent 0.15 and 0.16 only (0.16.31 in the menu; `.rtorrent.rc` is converted on `box upgrade rtorrent`), qBittorrent 5.3, Syncthing v2, FileBrowser Quantum in place of File Browser, which is archived upstream.
-   **ruTorrent**: `box rtx` works without svn and with ruTorrent 5; the [club-QuickBox](https://github.com/3z3qu13l/club-QuickBox) theme is installed for each user to pick; peer countries come from DB-IP's free database. There is no `/<user>` XMLRPC location: it let every PHP app behind nginx drive each user's rTorrent. External rTorrent clients (Sonarr, Radarr, autobrr, Transdroid, nzb360) use `https://<host>/rutorrent/plugins/httprpc/action.php` with the user's login.
-   **Platforms**: Debian 12/13 and Ubuntu 24.04/26.04, on amd64 and arm64 only.
-   **Ombi**: installs from its GitHub release on every OS, with the previous version and its databases put back when an upgrade does not start. Its apt repository, whose signing key current apt versions refuse, is not used.
-   **New box commands**: `box upgrade --all`, `box uninstall`, `box fix-downloads`, `box media-access`, `box logs`, `box status`.

## What is swizzin?
Swizzin is a light, modular seedbox solution that can be installed on Debian 12/13 or Ubuntu 24.04/26.04. The QuickBox package repo has been ported over for your installing pleasure.

Box has been revamped to reduce and consolidate the amount of commands you need to remember to manage your seedbox. More on this below. In addition to that, additional add-on packages can be installed during installation. No need to wait until the installer finishes! Now with unattended installs!

## Installation
You can either use the quick installation method (recommended) or you can wile out with installations options using the advanced setup.
### Quick Start
Just paste this in your terminal as root and go! It clones this fork to `/etc/swizzin`, then asks you all the necessary questions to get you set up. Use your arrow keys, tab (to go to next field), space (to select) and enter (to confirm) to navigate the interactive boxes.
```shell
apt-get -o DPkg::Lock::Timeout=600 update && apt-get -o DPkg::Lock::Timeout=600 install -y git
git clone https://github.com/3z3qu13l/swizzin.git /etc/swizzin
bash /etc/swizzin/setup.sh && . ~/.bashrc
```

`setup.sh` keeps the clone, and `box update` follows this fork. After a failure, run it again: it keeps the master it already created, with its password, and refuses another master name (add other users with `box adduser <name>`). It exits with an error when an app is not installed, or when the `--post-command` fails. Do not add `--local`: it would turn off `box update`. The one-line `s5n.sh` installer of upstream's docs installs upstream swizzin, not this fork.

### Make sure you are root

Either login directly as root or elevate to root with proper login settings with either `su -` or `sudo -i`.

Don't use `su` or something like `sudo -s` (which is the default under Ubuntu when using sudo). You won't be fully logged in as root and certain environment variables not having the full perspective of root will cause failures.

#### You can't tell me how to `su`! (`su` vs `su -`)
Since the inclusion of mandatory cracklib checks, we've seen an uptick in users having an issue passing the cracklib check as the installer can't seem to find the `cracklib-check` binary despite it being installed. This is because `/sbin` and derivative paths have not been properly set due to your chosen method of escalation. If you have troubles passing cracklib, then there's a very good chance you escalated to root with `su` instead of `su -`. `su` simply changes you to root user while `su -` goes through the entire login process and correctly resets all environmental variables as if you had logged in directly as root. Please always use `su -` when interacting with swizzin if this is your chosen method of privilege escalation.

More info [here](https://unix.stackexchange.com/questions/7013/why-do-we-use-su-and-not-just-su)


### swizdash, the web dashboard

swizdash is for every user, each with their own password. The master manages the whole server: install, remove, upgrade, start and stop any app, logs, system health. Another user sees only their own apps (their rTorrent, Deluge, qBittorrent…, ruTorrent and the download listings), starts, stops and restarts them, reads their logs, and sees their own torrents and quota and the server's load. It keeps its own port (8444 by default): it runs actions as root and refuses requests that do not come from its own address, which the apps on the main site must not share.
It replaces the original swizzin panel.

### Advanced setup

There's a whole bunch of options for the setup.sh to achieve custom/unattended setups, which you can read all about [in this article](https://swizzin.ltd/guides/advanced-setup). Here are a couple of examples what you can do with it.

Want to use your local swizzin clone as it is? Use the `--local` flag! If `/etc/swizzin` does not exist, setup links the clone's folder there; if it exists, setup keeps that tree and only adds `/etc/swizzin/.dev.lock`. Either way, `box update` then leaves the code alone.
```bash
git clone https://github.com/<your-fork>/swizzin.git
sudo bash swizzin/setup.sh --local
```

Want to specify the user and their password? And the packages to have installed? Give the password in `BOX_PASSWORD`, the user with `--user`, and add packages as arguments! The `--env` file below (`pass=`) works too. `--pass <password>` still works, but every account on the server can read it in the process list while the install runs.
```bash
BOX_PASSWORD=<password> bash /etc/swizzin/setup.sh --unattend qbittorrent nginx swizdash --user <name>
```

Want something a bit more complex, specify package install variables, don't want a super long command to type, and store the configuration? Use the `--env` flag with your custom `env` file! (see the [unattended.example.env](unattended.example.env) file for an example)
```bash
bash /etc/swizzin/setup.sh --env /path/to/your/env/file/here.env
```

### Supported Operating Systems

The two latest long-term support releases of each:

-   Debian 12/13
-   Ubuntu 24.04/26.04

### Security updates

swizzin upgrades the system once, at install, then only updates its apps: `box update` and `box upgrade` do not apply Debian or Ubuntu security fixes. The `unattended-upgrades` package applies them every day, and swizzin does not install it. Ubuntu ships it turned on, many Debian servers lack it. To check, this must print `"1"`:
```bash
apt-config dump APT::Periodic::Unattended-Upgrade
```
Otherwise, install it, and turn it on if the check still fails:
```bash
apt-get install -y unattended-upgrades
dpkg-reconfigure -plow unattended-upgrades
```
What to expect:

-   It installs security fixes, and on Debian also the stable point releases, every few months. Packages from other repositories (Plex, Jellyfin, Node.js…) are not included.
-   It never reboots the server. A kernel fix takes effect at the next reboot, and so may a library fix (OpenSSL) for services the update does not restart.
-   The services it updates restart for a few seconds. On Ubuntu, `needrestart` can also restart services using an updated library, torrent clients included.
-   The installer and `box` commands wait for it, up to 10 minutes.

### Server tuning

swizzin applies the tuning that is safe on every server. [Server tuning for seeding](docs/server-tuning.md) lists the settings it leaves to you, such as disks, upload slots and firewalls, and the common advice to skip on a seedbox.

### Uninstalling

`box uninstall` removes swizzin from the server: every installed app first, nginx last (most removals ask before deleting the app's data), then swizzin itself (`/etc/swizzin`, the `box` command, `/install`, the logs, the web passwords and the password files, `/root/.master.info` and `/root/.swizzin/users`). Run it as root in a terminal over SSH, not from a web terminal (Shell In A Box, Webmin): it removes them. It cannot be undone.

What stays: the users, their homes and files (the master keeps sudo), and the packages swizzin installs for itself (sudo, git, curl, fail2ban, cron...), which the server may have had before; the command lists them at the end so you can `apt purge` those you no longer need. A copy of the nginx and PHP settings, the private keys of the certificates included, stays in `/root/nginx-saved-<date>-<random>`. If an app fails to uninstall, it stops before removing swizzin: fix it, then run `box uninstall` again.

## Support and Help

Upstream swizzin's [documentation](https://swizzin.ltd/getting-started) still describes most commands; this README, the [app catalog](https://github.com/3z3qu13l/swizzin/wiki/App-catalog) and the [changelog](CHANGELOG.md) cover what the fork changed.

For this fork, open a [GitHub issue](https://github.com/3z3qu13l/swizzin/issues) for a bug, an app or a feature. Upstream's Discord supports upstream swizzin only.

## This is my box. There are many like it, but this one is mine
Box is a great tool, but it didn't quite do everything I wanted it to. That's why I've upgraded it and added a few commands intended to make your life a bit easier.

Box functions:

-   list - list all available packages in the repo and a description, if available.
    -   Usage: `box list`
-   install - installs a package from the script repository. Accepts one or more package.
    -   Usage: `box install sonarr radarr plex`
-   remove - removes an installed package. Accepts one or more package
    -   Usage: `box remove sonarr radarr`
-   adduser - adds a new user. Define a single user with the command.
    -   Usage: `box adduser freeloadingfriend`
    -   When an app or the disk quota could not be set up, or the command was cut, it exits with an error: run it again, it does only what is missing.
    -   Without a terminal, give the password in the environment: `BOX_PASSWORD=<password> box adduser freeloadingfriend`. A password given as a third argument still works, but every account on the server can read it in the process list while the command runs.
-   deluser - deletes the specified user. Define a single user with the command.
    -   Usage: `box deluser exgirlfriend`
    -   Without a terminal (cron, `ssh` without `-t`), confirm with the user's name: `DELUSER_CONFIRM=exgirlfriend box deluser exgirlfriend`
-   chpasswd - changes the password for a user. Define a single user with the command.
    -   Usage: `box chpasswd forgetfulfriend`
    -   Without a terminal: `BOX_PASSWORD=<password> box chpasswd forgetfulfriend`.
-   fix-downloads - makes files moved (`mv`) into a user's download folders openable from the web again: a moved file keeps its own permissions. Each user can run it with sudo and their own name.
    -   Usage: `sudo box fix-downloads freeloadingfriend`
-   media-access - lets a media server (plex, emby, jellyfin, calibreweb) read a library folder and what is added to it later, and nothing else in the home (calibreweb may also write there). Run it again after moving files in from elsewhere.
    -   Usage: `box media-access plex /home/user/media`
-   update - use this command to update your box with the newest changes from github
    -   Usage: `box update`
    -   It checks out `master` and resets `/etc/swizzin` to it: local changes and another branch checked out there are lost. `box update --dev` runs the update scripts of `/etc/swizzin` as it is, without git, as a `/etc/swizzin/.dev.lock` file does every time.
-   upgrade - upgrade the given package (available scripts are in scripts/upgrade)
    -   Usage: `box upgrade nginx`
    -   It runs `box update` first, git included: on a test copy of a branch, use `box upgrade --dev nginx` or keep `/etc/swizzin/.dev.lock`.
    -   `box upgrade --all` upgrades every installed package, except those that ask questions or rebuild for a long time, or migrate their data to a new major version (rtorrent, qbittorrent, deluge, nginx, syncthing). A failure does not stop the others, they are listed at the end. Some upgrade scripts do not report every error, so check the app if something looks off.
-   test - checks that the given installed packages run and answer (available tests are in scripts/tests)
    -   Usage: `box test qbittorrent`
    -   The result of each package's last test, and its date, is kept in swizdb (`/var/lib/swizzin/db/box-test/<package>`, written by root only) for `box status`.
    -   `--test` added to `install`, `remove`, `upgrade`, `update` or `adduser` (`box install sonarr --test`) runs `box test` on every installed package once the command is done; a `/etc/swizzin/.test.lock` file does it after every command.
-   status - one screen to see whether the server is fine: swizzin's commit against `origin/master` (as of the last fetch), the OS, uptime and whether a reboot is required; for each installed package its service (per-user packages: how many instances are up), restarts, active since, web address, version and last `box test` result; disk use of `/` and `/home`, memory, failed services; then the problems found (a service not active, a disk 90 % full or more, a failed last test, a failed service). It exits `0` without a problem, `1` with one, `2` when it cannot read the state, for cron or scripts. Versions need swizdash, whose catalog says how to read them, and show only for packages whose version is read from a file or the package manager (the dashboard shows the others, read from the app itself); the latest GitHub release of each package is checked by `box status --refresh` and kept 6 hours, apt packages are compared with apt's lists. Only `--refresh` uses the network.
    -   Usage: `box status`, `box status --refresh`
-   logs - shows the last 100 lines of an installed package's journal, without knowing its service name (per-user packages: every user's instance, or the one of the user given). `-f` follows it, `-n <lines>` shows more or fewer lines. When swizdash is installed, it also says where the package writes its own log.
    -   Usage: `box logs qbittorrent`, `box logs qbittorrent friend -f`, `box logs sonarr -n 500`
-   rtx - starts the r(u)Torrent extras management interface (`rtx` alone will also do)
    -   Usage: `box rtx` or `rtx`
-   setdisk - sets a user's disk quota (MB, GB or TB, no decimals; `max` removes it), once `box install quota` is done. Without a size it asks for one. A command of its own, not a `box` one.
    -   Usage: `setdisk freeloadingfriend 500GB`
-   uninstall - removes every installed package (most removals ask before deleting the app's data), nginx last, then swizzin itself. The users, their homes and files, and the packages swizzin installs for itself (sudo, git, curl, fail2ban...) stay: it lists them at the end. Run it in a terminal over SSH.
    -   Usage: `box uninstall`


## Contributing
Bug fixes, improvements and new applications are welcome as Pull Requests on this fork. Please read the [Contributing guideline](CONTRIBUTING.md) first: it keeps the code clean and the scripts safe on shared servers. To discuss a change, open an issue.
