#!/bin/bash
# Flood uninstaller
# Author: liara

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

readarray -t users < <(_get_user_list)

for user in ${users[@]}; do
    systemctl disable flood@${user} --now -q
    rm_as_user "$user" "/home/${user}/.config/flood"
done

if [[ -f /install/.flood.lock ]]; then
    rm -f /etc/nginx/apps/flood.conf
    rm -f /etc/nginx/conf.d/*.flood.conf
    nginx_reload
fi

npm -g remove flood >> "$log" 2>&1

rm -f /etc/systemd/system/flood@.service /etc/systemd/system/flood@*.service.d/swizzin-port.conf
rmdir /etc/systemd/system/flood@*.service.d 2> /dev/null
systemctl daemon-reload
rm -f /install/.flood.lock
