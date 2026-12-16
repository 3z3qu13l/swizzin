#!/bin/bash
# Medusa Uninstaller for Swizzin
# Author: liara

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

remove_unit medusa

sudo rm /etc/nginx/apps/medusa.conf > /dev/null 2>&1
nginx_reload
# its settings, shows and history stay in its folder unless the master asks; MEDUSA_PURGE=yes answers without a question
if ask_purge medusa "Delete Medusa's settings, shows and history in /opt/medusa?"; then
    rm_owned_dir /opt/medusa
else
    echo_info "Medusa stays in /opt/medusa, its settings, shows and history included: a new install uses them again"
fi
rm -rf /opt/.venv/medusa
if [ -z "$(ls -A /opt/.venv)" ]; then
    rm -rf /opt/.venv
fi

sudo rm /install/.medusa.lock
