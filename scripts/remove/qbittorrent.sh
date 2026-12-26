#!/bin/bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/libtorrent
. /etc/swizzin/sources/functions/libtorrent

# the downloads always stay
remove_instances qbittorrent "qBittorrent torrents and settings" "a new install uses the torrents again, with new settings" .config/qBittorrent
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

_download_listing_drop qbtindex torrents/qbittorrent
nginx_app_remove qbittorrent /etc/nginx/apps/qbittorrent.conf /etc/nginx/conf.d/swizzin-*.qbittorrent.conf
rm /install/.qbittorrent.lock
