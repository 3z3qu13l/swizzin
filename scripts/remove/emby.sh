#!/bin/bash
# Removal script for emby

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

systemctl disable --now -q emby-server
dpkg --remove emby-server >> "$log" 2>&1
if [[ $(dpkg-query -W -f='${db:Status-Status}' emby-server 2> /dev/null) == installed ]]; then
    echo_error "emby-server could not be removed, see $log"
    exit 1
fi
# before the purge: it may delete the account, and its entries would stay under its uid, for the next account to get it
_media_access_drop emby >> "$log" 2>&1
if [[ -f /etc/apt/sources.list.d/emby-server.list ]]; then
    rm /etc/apt/sources.list.d/emby-server.list
fi
rm -rf /opt/emby-server
# its library database, metadata and settings stay, with the account that owns them, unless the master asks;
# EMBY_PURGE=yes answers without a question
if [[ $EMBY_PURGE == yes ]] || { [[ -z $EMBY_PURGE ]] && ask "Delete Emby's library database, metadata and settings in /var/lib/emby?" N; }; then
    dpkg --purge emby-server >> "$log" 2>&1
    rm -rf /var/lib/emby /etc/emby-server.conf
    userdel emby > /dev/null 2>&1
    groupdel emby > /dev/null 2>&1
fi
rm -rf /etc/nginx/apps/emby.conf
nginx_reload
rm -rf /install/.emby.lock
