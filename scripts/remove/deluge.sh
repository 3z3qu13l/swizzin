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
#shellcheck source=sources/functions/deluge
. /etc/swizzin/sources/functions/deluge
#shellcheck source=sources/functions/libtorrent
. /etc/swizzin/sources/functions/libtorrent

readarray -t users < <(_get_user_list)
# the users' torrents, labels and settings stay unless the master asks; DELUGE_PURGE=yes answers without a question.
# The downloads always stay
purge=
ask_purge deluge "Delete the users' Deluge torrents, settings and watch folders in ~/.config/deluge and ~/dwatch?" && purge=1
for u in "${users[@]}"; do
    systemctl disable --now -q "deluged@$u"
    systemctl disable --now -q "deluge-web@$u"
    [[ -n $purge ]] && rm_as_user "$u" "/home/$u/.config/deluge" "/home/${u}/dwatch"
done
[[ -z $purge ]] && echo_info "The users' Deluge torrents stay in ~/.config/deluge: a new install uses them again, with new settings"

rm /etc/systemd/system/deluged@.service
rm /etc/systemd/system/deluge-web@.service
# masked by an install that stopped during apt
systemctl unmask -q deluged.service deluge-web.service >> "$log" 2>&1
systemctl daemon-reload
apt_remove --purge '^deluge.*'
# swizzin's build or the distribution's; apt stops the script on a name it does not know (universe off on Ubuntu)
check_installed python3-libtorrent && apt_remove python3-libtorrent

if [[ ! -f /install/.qbittorrent.lock ]]; then
    apt_remove --purge '^libtorrent-rasterbar*'
fi
libtorrent_remove_leftovers qbittorrent deluge-common python3-libtorrent

rm -f /etc/nginx/apps/deluge.conf > /dev/null 2>&1
served=$(_served_rel /etc/nginx/apps/dindex.conf torrents/deluge)
rm -f /etc/nginx/apps/dindex.conf > /dev/null 2>&1
rm -f /etc/nginx/conf.d/swizzin-*.deluge.conf > /dev/null 2>&1
nginx_reload
for u in "${users[@]}"; do
    _www_acl_drop "$u" "$served" >> "$log" 2>&1
done

rm /install/.deluge.lock
rm /install/.delugeweb.lock
