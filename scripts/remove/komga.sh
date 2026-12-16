#!/bin/bash
# Komga remover. Java 25 stays: other apps may use it.

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

user=$(_get_master_username)
remove_unit komga
rm_if_exists /opt/komga
# its database and settings stay unless the master asks; KOMGA_PURGE=yes answers without a question
if ask_purge komga "Delete Komga's database and settings in /home/${user}/.config/komga?"; then
    rm_as_user "$user" "/home/${user}/.config/komga"
else
    echo_info "Komga's data stays in /home/${user}/.config/komga: a new install uses it again"
fi
if [[ -f /install/.nginx.lock ]]; then
    rm_if_exists /etc/nginx/apps/komga.conf
    systemctl reload nginx
fi
rm_if_exists /install/.komga.lock
