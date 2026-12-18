#!/bin/bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/libtorrent
. /etc/swizzin/sources/functions/libtorrent

mapfile -t users < <(_get_user_list)
# the users' torrents and settings stay unless the master asks; QBITTORRENT_PURGE=yes answers without a question.
# The downloads always stay
purge=
ask_purge qbittorrent "Delete the users' qBittorrent torrents and settings in ~/.config/qBittorrent?" && purge=1
for user in "${users[@]}"; do
    systemctl disable --now -q "qbittorrent@${user}"
    [[ -n $purge ]] && rm_as_user "${user}" "/home/${user}/.config/qBittorrent"
done
[[ -z $purge ]] && echo_info "The users' qBittorrent torrents stay in ~/.config/qBittorrent: a new install uses them again, with new settings"
rm -f /etc/systemd/system/qbittorrent@.service
systemctl daemon-reload
# swizzin's packages (libtorrent-rasterbar, qt6-swizzin, zlib-ng) are in no apt source: apt stops the script on a
# name it does not know
for pkg in qbittorrent-nox libtorrent-rasterbar qt6-swizzin zlib-ng; do
    check_installed "$pkg" && apt_remove "$pkg"
done
libtorrent_remove_leftovers deluge qbittorrent-nox libtorrent-rasterbar

if [[ ! -f /install/.deluge.lock ]]; then
    apt_remove --purge '^libtorrent-rasterbar*'
    check_installed python3-libtorrent && apt_remove python3-libtorrent
fi

rm -f /etc/nginx/apps/qbittorrent.conf
served=$(_served_rel /etc/nginx/apps/qbtindex.conf torrents/qbittorrent)
rm -f /etc/nginx/apps/qbtindex.conf
rm -f /etc/nginx/conf.d/swizzin-*.qbittorrent.conf
nginx_reload
for user in "${users[@]}"; do
    _www_acl_drop "$user" "$served" >> "$log" 2>&1
done
rm /install/.qbittorrent.lock
