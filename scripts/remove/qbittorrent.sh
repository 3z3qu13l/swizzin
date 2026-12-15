#!/bin/bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/libtorrent
. /etc/swizzin/sources/functions/libtorrent

mapfile -t users < <(_get_user_list)
for user in ${users[@]}; do
    systemctl disable --now -q qbittorrent@${user}
    rm_as_user "${user}" "/home/${user}/.config/qBittorrent"
done
rm -f /etc/systemd/system/qbittorrent@.service
systemctl daemon-reload
# swizzin's packages (libtorrent-rasterbar, qt6-swizzin, zlib-ng) are in no apt source: apt stops the script on a
# name it does not know
for pkg in qbittorrent-nox libtorrent-rasterbar qt6-swizzin zlib-ng; do
    check_installed "$pkg" && apt_remove "$pkg"
done

if [[ ! -f /install/.deluge.lock ]]; then
    apt_remove --purge '^libtorrent-rasterbar*'
    check_installed python3-libtorrent && apt_remove python3-libtorrent
fi

rm -f /etc/nginx/apps/qbittorrent.conf
served=$(_served_rel /etc/nginx/apps/qbtindex.conf torrents/qbittorrent)
rm -f /etc/nginx/apps/qbtindex.conf
rm -f /etc/nginx/conf.d/*.qbittorrent.conf
nginx_reload
for user in "${users[@]}"; do
    _www_acl_drop "$user" "$served" >> "$log" 2>&1
done
rm /install/.qbittorrent.lock
