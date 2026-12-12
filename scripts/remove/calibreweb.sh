#!/bin/bash

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

rm -rf /opt/.venv/calibreweb
rm -rf /opt/calibreweb
rm -rf /opt/kepubify
rm -f /usr/local/bin/kepubify

remove_unit calibreweb

if [[ -f /install/.nginx.lock ]]; then
    rm /etc/nginx/apps/calibreweb.conf
    systemctl reload nginx
fi

if library=$(swizdb get calibre/library_path) && library=$(readlink -f -- "$library") && [[ -d $library ]]; then
    # the books calibre-web added would stay owned by its uid, for the next account to get it. First, so
    # _media_acl_drop, run as the owner, reaches them too
    chown -R --from=calibreweb "$(stat -c %U "$library")": "$library"
    _media_acl_drop calibreweb "$library" >> "$log" 2>&1
fi
_media_access_drop calibreweb >> "$log" 2>&1
userdel calibreweb -f -r >> "$log" 2>&1

if [ ! -f /install/.calibrecs.lock ] && [ ! -f /install/.calibre.lock ]; then
    echo_log_only "Clearing calibre swizdb"
    swizdb clear calibre/library_path
    swizdb clear calibre/library_user
fi

rm /install/.calibreweb.lock
