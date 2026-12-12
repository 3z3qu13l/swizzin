![swizzin](http://i.imgur.com/JZlDKP1.png)

[![Discord](https://img.shields.io/discord/577667871727943696?logo=discord&logoColor=white)](https://discord.gg/sKjs9UM)  ![GitHub](https://img.shields.io/github/license/3z3qu13l/swizzin) ![GitHub commit activity](https://img.shields.io/github/commit-activity/m/3z3qu13l/swizzin) ![GitHub code size in bytes](https://img.shields.io/github/languages/code-size/3z3qu13l/swizzin)

# 3.15.0 Stable

[website](https://swizzin.ltd) \| [docs](https://swizzin.ltd/getting-started) \| [discord](https://discord.gg/bDFqAUF)

Please use [Discord](https://discord.gg/bDFqAUF) for all community functions, and [GitHub discussions](https://github.com/swizzin/swizzin/discussions) for feature requests and to raise issues.

## About this fork

This is [3z3qu13l/swizzin](https://github.com/3z3qu13l/swizzin), a fork of [swizzin/swizzin](https://github.com/swizzin/swizzin). Changes are made and reviewed here, nothing is pushed upstream. Compared to upstream it adds:

-   **swizdash** (`box install swizdash`): a web dashboard from [3z3qu13l/swizzin-dashboard](https://github.com/3z3qu13l/swizzin-dashboard) on its own HTTPS port (8444 by default). Every user logs in with their own password: the master manages the whole server, each other user only their own apps (see [swizdash or the panel](#swizdash-or-the-panel)). It starts, stops and opens the apps, installs and removes them with `box`, lists every torrent of rTorrent, qBittorrent, Transmission and Deluge, and shows the system: live usage, 30 days of history, traffic, hardware, RAID and SMART, Fail2Ban, pending updates. It runs unprivileged, with a root helper that checks every request.
-   **rTorrent / libtorrent 0.16.28** in the version menu. `.rtorrent.rc` is converted to the renamed commands, and back, on `box upgrade rtorrent` ([#3](https://github.com/3z3qu13l/swizzin/pull/3)).
-   **rTorrent 0.15 and 0.16 only**: 0.9.6 to 0.10.0 are no longer offered (`RTORRENT_VERSION` must name one of the menu's versions), and `box rtx` supports ruTorrent 5 and later.
-   **Pending upstream pull requests**: security fixes, a new fancyindex theme and File Browser fixes ([#1](https://github.com/3z3qu13l/swizzin/pull/1)).
-   **File Browser retired**: archived upstream with no more security fixes, it is no longer installed; `box install filebrowserquantum` replaces it ([#5](https://github.com/3z3qu13l/swizzin/pull/5), swizzin/swizzin#1243).
-   **Ubuntu 26.04** (resolute) support: nginx no longer asks for `php-opcache`, which PHP 8.5 builds in, and Deluge's libtorrent links the jitterentropy library that Ubuntu's OpenSSL needs.
-   **Ombi 4.53**: the package's install script fails on every OS, since it still looks for a file the package moved. `box install ombi` works around it. After an `apt upgrade` of an existing Ombi to 4.53, run `box update` to finish it.
-   **`box rtx` without svn**: plugins and themes install again, since GitHub [shut down svn in 2024](https://github.blog/changelog/2024-01-08-subversion-has-been-sunset/). ruTorrent's own ones are restored from its local copy ([#7](https://github.com/3z3qu13l/swizzin/pull/7), swizzin/swizzin#1193, swizzin/swizzin#1233).
-   **ruTorrent theme**: [club-QuickBox](https://github.com/QuickBox/club-QuickBox) is installed with ruTorrent, and each user can pick it in ruTorrent's settings (the default theme is unchanged). It comes from swizzin's fork, [3z3qu13l/club-QuickBox](https://github.com/3z3qu13l/club-QuickBox) (branch `main`), which keeps the torrent list from jumping back up when the system asks for reduced motion. Existing installs can add it with `box rtx`, and `box update` moves a theme cloned from QuickBox to the fork. If GitHub cannot provide it, the copy kept in `sources/vendor` is installed instead, and `box update` switches back to GitHub once it is reachable.
-   **No `/<user>` XMLRPC location**: it let every PHP app behind nginx drive each user's rTorrent, which runs any command it is sent. External rTorrent clients (Sonarr, Radarr, autobrr, Transdroid, nzb360) use `https://<host>/rutorrent/plugins/httprpc/action.php` with the user's login, ruTorrent being required. Without ruTorrent, only the user (and Flood, which runs as them) reaches the socket.

## What is swizzin?
Swizzin is a light, modular seedbox solution that can be installed on Debian 12/13 or Ubuntu 24.04/26.04. The QuickBox package repo has been ported over for your installing pleasure, including the panel -- if you so choose!

Box has been revamped to reduce and consolidate the amount of commands you need to remember to manage your seedbox. More on this below. In addition to that, additional add-on packages can be installed during installation. No need to wait until the installer finishes! Now with unattended installs!

## Installation
You can either use the quick installation method (recommended) or you can wile out with installations options using the advanced setup.
### Quick Start
Just paste this in your terminal as root and go! This will ask you all the necessary questions to get you set up. Use your arrow keys, tab (to go to next field), space (to select) and enter (to confirm) to navigate the interactive boxes.

Using `wget`:
```shell
bash <(wget -qO - s5n.sh) && . ~/.bashrc
```

Using `curl`:
```shell
bash <(curl -sL s5n.sh) && . ~/.bashrc
```

These commands install upstream swizzin. To install this fork instead, clone it to `/etc/swizzin` first, as root (see below). `setup.sh` then keeps it, and `box update` follows this fork. Do not add `--local`: it would turn off `box update`.
```shell
apt-get update && apt-get install -y git
git clone https://github.com/3z3qu13l/swizzin.git /etc/swizzin
bash /etc/swizzin/setup.sh && . ~/.bashrc
```

### Make sure you are root

Either login directly as root or elevate to root with proper login settings with either `su -` or `sudo -i`.

Don't use `su` or something like `sudo -s` (which is the default under Ubuntu when using sudo). You won't be fully logged in as root and certain environment variables not having the full perspective of root will cause failures.

#### You can't tell me how to `su`! (`su` vs `su -`)
Since the inclusion of mandatory cracklib checks, we've seen an uptick in users having an issue passing the cracklib check as the installer can't seem to find the `cracklib-check` binary despite it being installed. This is because `/sbin` and derivative paths have not been properly set due to your chosen method of escalation. If you have troubles passing cracklib, then there's a very good chance you escalated to root with `su` instead of `su -`. `su` simply changes you to root user while `su -` goes through the entire login process and correctly resets all environmental variables as if you had logged in directly as root. Please always use `su -` when interacting with swizzin if this is your chosen method of privilege escalation.

More info [here](https://unix.stackexchange.com/questions/7013/why-do-we-use-su-and-not-just-su)


### swizdash or the panel

-   **swizdash** is for every user, each with their own password. The master manages the whole server: install, remove, upgrade, start and stop any app, logs, system health. Another user sees only their own apps (their rTorrent, Deluge, qBittorrent…, ruTorrent and the download listings), starts, stops and restarts them, reads their logs, and sees their own torrents and quota and the server's load. It keeps its own port (8444 by default): it runs actions as root and refuses requests that do not come from its own address, which the apps on the main site must not share.
-   **The panel** (`box install panel`, the original swizzin web panel) lets each user see and restart their own apps; it cannot install or remove apps. It serves `https://<server>/`.

### Advanced setup

_This feature is fresh AF! If you'd like to help us improve this, please chat with us in the Discord_

There's a whole bunch of options for the setup.sh to achieve custom/unattended setups, which you can read all about [in this article](https://swizzin.ltd/guides/advanced-setup). Here are a couple of examples what you can do with it.

Want to use your local swizzin clone as it is? Use the `--local` flag! If `/etc/swizzin` does not exist, setup links the clone's folder there; if it exists, setup keeps that tree and only adds `/etc/swizzin/.dev.lock`. Either way, `box update` then leaves the code alone.
```bash
git clone https://github.com/<your-fork>/swizzin.git
sudo bash swizzin/setup.sh --local
```

Want to specify the user and their password? And the packages to have installed? Use the `--user` and `--pass` flags, and add packages as arguments!
```bash
bash /etc/swizzin/setup.sh --unattend qbittorrent nginx panel --user tester --pass test1234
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

`box uninstall` removes swizzin from the server: every installed app first, nginx last (most removals ask before deleting the app's data), then swizzin itself (`/etc/swizzin`, the `box` command, `/install`, the logs, the web passwords and the password files in `/root`). Run it as root in a terminal over SSH, not from a web terminal (Shell In A Box, Webmin): it removes them. It cannot be undone.

What stays: the users, their homes and files (the master keeps sudo), and the packages swizzin installs for itself (sudo, git, curl, fail2ban, cron...), which the server may have had before; the command lists them at the end so you can `apt purge` those you no longer need. If an app fails to uninstall, it stops before removing swizzin: fix it, then run `box uninstall` again.

## Support and Help

If you have any questions, please read the [documentation](https://swizzin.ltd/getting-started) first. If you still have questions or would like to bounce some ideas off other humans, feel free to join us in [discord](https://discord.gg/bDFqAUF).

Do not use GitHub issues for technical support or feature requests. GitHub issues are only to be used to report bugs and other issues with the project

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
-   deluser - deletes the specified user. Define a single user with the command.
    -   Usage: `box deluser exgirlfriend`
    -   Without a terminal (cron, `ssh` without `-t`), confirm with the user's name: `DELUSER_CONFIRM=exgirlfriend box deluser exgirlfriend`
-   chpasswd - changes the password for a user. Define a single user with the command.
    -   Usage: `box chpasswd forgetfulfriend`
-   fix-downloads - makes files moved (`mv`) into a user's download folders openable from the web again: a moved file keeps its own permissions. Each user can run it with sudo and their own name.
    -   Usage: `sudo box fix-downloads freeloadingfriend`
-   media-access - lets a media server (plex, emby, jellyfin, calibreweb) read a library folder and what is added to it later, and nothing else in the home (calibreweb may also write there). Run it again after moving files in from elsewhere.
    -   Usage: `box media-access plex /home/user/media`
-   update - use this command to update your box with the newest changes from github
    -   Usage: `box update`
-   upgrade - upgrade the given package (available scripts are in scripts/upgrade)
    -   Usage: `box upgrade nginx`
    -   `box upgrade --all` upgrades every installed package, except those that ask questions or rebuild for a long time, or migrate their data to a new major version (rtorrent, qbittorrent, deluge, nginx, syncthing). A failure does not stop the others, they are listed at the end. Some upgrade scripts do not report every error, so check the app if something looks off.
-   test - checks that the given installed packages run and answer (available tests are in scripts/tests)
    -   Usage: `box test qbittorrent`
-   rtx - starts the r(u)Torrent extras management interface (`rtx` alone will also do)
    -   Usage: `box rtx` or `rtx`
-   uninstall - removes every installed package (most removals ask before deleting the app's data), nginx last, then swizzin itself. The users, their homes and files, and the packages swizzin installs for itself (sudo, git, curl, fail2ban...) stay: it lists them at the end. Run it in a terminal over SSH.
    -   Usage: `box uninstall`


## Contributing
We welcome any bug fixes, improvements or new applications submitted through Pull Requests. We have a short [Contributing guideline](CONTRIBUTING.md) that we'd like you to consult before so that we can keep our code clean and organized and keep your submissions supported properly.

We're more than happy to talk about any changes to our codebase on the Discord server which you can find an invite link to on the top of this page.
