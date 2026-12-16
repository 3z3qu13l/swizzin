#!/usr/bin/env bash

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

master=$(_get_master_username)

remove_unit calibrecs

# its user database stays unless the master asks; CALIBRECS_PURGE=yes answers without a question
if ask_purge calibrecs "Delete the Calibre content server's users in /home/${master}/.config/calibrecs?"; then
    rm_as_user "$master" "/home/${master}/.config/calibrecs"
else
    echo_info "The Calibre content server's users stay in /home/${master}/.config/calibrecs: a new install uses them again"
fi

if [[ -f /install/.nginx.lock ]]; then
    rm /etc/nginx/apps/calibrecs.conf
    systemctl reload nginx
fi

if [ ! -f /install/.calibreweb.lock ] && [ ! -f /install/.calibre.lock ]; then
    echo_log_only "Clearing calibre swizdb"
    swizdb clear calibre/library_path
fi

rm /install/.calibrecs.lock
