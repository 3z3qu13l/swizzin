#!/bin/bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

user=$(cut -d: -f1 < /root/.master.info)

remove_unit sabnzbd
rm -rf /opt/sabnzbd
# its queue, history and settings stay unless the master asks; SABNZBD_PURGE=yes answers without a question
if ask_purge sabnzbd "Delete SABnzbd's queue, history and settings in /home/${user}/.config/sabnzbd?"; then
    rm_as_user "$user" "/home/$user/.config/sabnzbd"
else
    echo_info "SABnzbd's data stays in /home/${user}/.config/sabnzbd: a new install keeps its queue and history, but writes a new sabnzbd.ini (servers and categories to set again)"
fi
rm -rf /opt/.venv/sabnzbd
if [ -z "$(ls -A /opt/.venv)" ]; then
    rm -rf /opt/.venv
fi
rm -f /etc/nginx/apps/sabnzbd.conf
nginx_reload
rm /install/.sabnzbd.lock
