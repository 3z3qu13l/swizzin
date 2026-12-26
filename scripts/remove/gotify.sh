#!/bin/bash
# Gotify remover

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

user=$(_get_master_username)
remove_app gotify Gotify "messages, apps and settings" "/home/${user}/.config/gotify" "$user" /opt/gotify
