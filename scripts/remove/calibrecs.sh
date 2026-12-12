#!/usr/bin/env bash

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

master=$(_get_master_username)

remove_unit calibrecs

rm_as_user "$master" "/home/${master}/.config/calibrecs"

if [[ -f /install/.nginx.lock ]]; then
    rm /etc/nginx/apps/calibrecs.conf
    systemctl reload nginx
fi

if [ ! -f /install/.calibreweb.lock ] && [ ! -f /install/.calibre.lock ]; then
    echo_log_only "Clearing calibre swizdb"
    swizdb clear calibre/library_path
fi

rm /install/.calibrecs.lock
