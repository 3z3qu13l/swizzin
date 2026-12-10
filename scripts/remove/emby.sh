#!/bin/bash
# Removal script for emby

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

systemctl disable --now -q emby-server
# first: the package's purge may delete the account, and its entries would stay under its uid, for the next account to
# get it
_media_access_drop emby >> "$log" 2>&1
dpkg --purge emby-server >> "$log" 2>&1
if [[ $(dpkg-query -W -f='${db:Status-Status}' emby-server 2> /dev/null) == installed ]]; then
    echo_error "emby-server could not be removed, see $log"
    exit 1
fi
if [[ -f /etc/apt/sources.list.d/emby-server.list ]]; then
    rm /etc/apt/sources.list.d/emby-server.list
fi
# its library database and metadata, its settings and its account, as for Plex
rm -rf /var/lib/emby /opt/emby-server /etc/emby-server.conf
userdel emby > /dev/null 2>&1
groupdel emby > /dev/null 2>&1
rm -rf /etc/nginx/apps/emby.conf
nginx_reload
rm -rf /install/.emby.lock
