#!/bin/bash
# Uninstall for deluge package on swizzin
# [swizzin :: Uninstaller for Deluge package]
# Author: liara
#
# swizzin Copyright (C) 2019
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.
#
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/libtorrent
. /etc/swizzin/sources/functions/libtorrent
#shellcheck source=sources/functions/fail2ban
. /etc/swizzin/sources/functions/fail2ban

f2b_app_jail_remove deluge
# the downloads always stay
remove_units=(deluged@ deluge-web@)
remove_instances deluge "Deluge torrents, settings and watch folders" "a new install uses them again, with new settings" .config/deluge dwatch
# masked by an install that stopped during apt
systemctl unmask -q deluged.service deluge-web.service >> "$log" 2>&1
apt_remove --purge '^deluge.*'
# swizzin's build or the distribution's; apt stops the script on a name it does not know (universe off on Ubuntu)
check_installed python3-libtorrent && apt_remove python3-libtorrent

if [[ ! -f /install/.qbittorrent.lock ]]; then
    apt_remove --purge '^libtorrent-rasterbar*'
fi
libtorrent_remove_leftovers qbittorrent deluge-common python3-libtorrent

_download_listing_drop dindex torrents/deluge
nginx_app_remove deluge /etc/nginx/apps/deluge.conf /etc/nginx/conf.d/swizzin-*.deluge.conf
rm /install/.deluge.lock
rm /install/.delugeweb.lock
