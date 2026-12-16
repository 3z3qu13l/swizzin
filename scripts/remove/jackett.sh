#!/bin/bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

username=$(cut -d: -f1 < /root/.master.info)

# stopped first: Jackett writes its config again when it stops
systemctl stop -q jackett@${username}
systemctl disable -q jackett@${username}
rm_as_user "$username" "/home/${username}/Jackett"
rm /install/.jackett.lock
# its indexers and settings stay unless the master asks; JACKETT_PURGE=yes answers without a question
if ask_purge jackett "Delete Jackett's indexers and settings in /home/${username}/.config/Jackett?"; then
    rm_as_user "$username" "/home/${username}/.config/Jackett"
else
    echo_info "Jackett's indexers stay in /home/${username}/.config/Jackett: a new install keeps them, with a new API key for the apps that use it"
fi

rm /etc/systemd/system/jackett@.service
systemctl daemon-reload
rm -f /etc/nginx/apps/jackett.conf
nginx_reload
