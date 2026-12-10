#!/bin/bash
# Komga remover. Java 25 stays: other apps may use it.

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

user=$(_get_master_username)
remove_unit komga
rm_if_exists /opt/komga
_as_user "$user" rm -rf "/home/${user}/.config/komga" 2>> "$log"
if [[ -f /install/.nginx.lock ]]; then
    rm_if_exists /etc/nginx/apps/komga.conf
    systemctl reload nginx
fi
rm_if_exists /install/.komga.lock
