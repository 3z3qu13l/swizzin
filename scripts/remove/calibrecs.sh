#!/usr/bin/env bash

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

if [ -z "$CALIBRE_LIBRARY_USER" ]; then
    if ! CALIBRE_LIBRARY_USER="$(swizdb get calibre/library_user)"; then
        CALIBRE_LIBRARY_USER=$(_get_master_username)
    fi
fi

remove_unit calibrecs

_as_user "$CALIBRE_LIBRARY_USER" rm -rf "/home/${CALIBRE_LIBRARY_USER}/.config/calibrecs"

if [[ -f /install/.nginx.lock ]]; then
    rm /etc/nginx/apps/calibrecs.conf
    systemctl reload nginx
fi

if [ ! -f /install/.calibreweb.lock ] && [ ! -f /install/.calibre.lock ]; then
    echo_log_only "Clearing calibre swizdb"
    swizdb clear calibre/library_path
    swizdb clear calibre/library_user
fi

rm /install/.calibrecs.lock
