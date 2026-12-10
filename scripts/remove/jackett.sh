#!/bin/bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

username=$(cut -d: -f1 < /root/.master.info)

# stopped first: Jackett writes its config again when it stops
systemctl stop -q jackett@${username}
systemctl disable -q jackett@${username}
rm_as_user "$username" "/home/${username}/Jackett"
rm /install/.jackett.lock
rm_as_user "$username" "/home/${username}/.config/Jackett"

rm /etc/systemd/system/jackett@.service
systemctl daemon-reload
rm -f /etc/nginx/apps/jackett.conf
nginx_reload
if [[ -f /etc/init.d/jackett ]]; then
    systemctl stop -q jackett
    rm /etc/init.d/jackett
    update-rc.d -f jackett remove
    systemctl daemon-reload
fi
