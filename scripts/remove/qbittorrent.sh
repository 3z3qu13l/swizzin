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
dpkg -r qbittorrent-nox > /dev/null 2>&1
dpkg -r libtorrent-rasterbar > /dev/null 2>&1

if [[ ! -f /install/.deluge.lock ]]; then
    apt_remove --purge '^libtorrent-rasterbar*'
    dpkg -r python3-libtorrent > /dev/null 2>&1
fi

if check_installed qt6-swizzin; then
    dpkg -r qt6-swizzin > /dev/null 2>&1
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
