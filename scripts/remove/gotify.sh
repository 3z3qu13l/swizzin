#!/bin/bash
# Gotify remover

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

user=$(_get_master_username)
remove_unit gotify
rm_if_exists /opt/gotify /opt/gotify.old /opt/gotify.new
rm_as_user "$user" "/home/${user}/.config/gotify"
rm_if_exists /etc/nginx/apps/gotify.conf
nginx_reload
rm_if_exists /install/.gotify.lock
