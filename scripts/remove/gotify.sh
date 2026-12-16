#!/bin/bash
# Gotify remover

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

user=$(_get_master_username)
remove_unit gotify
rm_if_exists /opt/gotify /opt/gotify.old /opt/gotify.new
# its messages, apps and settings stay unless the master asks; GOTIFY_PURGE=yes answers without a question
if ask_purge gotify "Delete Gotify's messages, apps and settings in /home/${user}/.config/gotify?"; then
    rm_as_user "$user" "/home/${user}/.config/gotify"
else
    echo_info "Gotify's data stays in /home/${user}/.config/gotify: a new install uses it again"
fi
rm_if_exists /etc/nginx/apps/gotify.conf
nginx_reload
rm_if_exists /install/.gotify.lock
