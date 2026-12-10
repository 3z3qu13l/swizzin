#!/bin/bash
# Gotify remover

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

user=$(_get_master_username)
remove_unit gotify
rm_if_exists /opt/gotify
_as_user "$user" rm -rf "/home/${user}/.config/gotify" 2>> "$log"
rm_if_exists /etc/nginx/apps/gotify.conf
nginx_reload
rm_if_exists /install/.gotify.lock
