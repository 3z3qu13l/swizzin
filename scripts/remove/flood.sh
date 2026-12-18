#!/bin/bash
# Flood uninstaller
# Author: liara

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

readarray -t users < <(_get_user_list)
# the users' Flood accounts and settings stay unless the master asks; FLOOD_PURGE=yes answers without a question
purge=
ask_purge flood "Delete the users' Flood accounts and settings in ~/.config/flood?" && purge=1

for user in "${users[@]}"; do
    systemctl disable "flood@${user}" --now -q
    [[ -n $purge ]] && rm_as_user "$user" "/home/${user}/.config/flood"
done
[[ -z $purge ]] && echo_info "The users' Flood accounts and settings stay in ~/.config/flood: a new install uses them again"

if [[ -f /install/.flood.lock ]]; then
    rm -f /etc/nginx/apps/flood.conf
    rm -f /etc/nginx/conf.d/swizzin-*.flood.conf
    nginx_reload
fi

rm -rf /opt/flood /opt/flood.new /opt/flood.old

rm -f /etc/systemd/system/flood@.service /etc/systemd/system/flood@*.service.d/swizzin-port.conf
rmdir /etc/systemd/system/flood@*.service.d 2> /dev/null
systemctl daemon-reload
rm -f /install/.flood.lock
