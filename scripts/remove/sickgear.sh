#!/bin/bash
#
# Uninstaller for SickGear
#
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

remove_unit sickgear
sudo rm /etc/nginx/apps/sickgear.conf > /dev/null 2>&1
sudo rm /install/.sickgear.lock
nginx_reload
# its settings, shows and history stay in its folder unless the master asks; SICKGEAR_PURGE=yes answers without a question
if ask_purge sickgear "Delete SickGear's settings, shows and history in /opt/sickgear?"; then
    rm_owned_dir /opt/sickgear
else
    echo_info "SickGear stays in /opt/sickgear, its settings, shows and history included: a new install uses them again"
fi
rm -rf /opt/.venv/sickgear
if [ -z "$(ls -A /opt/.venv)" ]; then
    rm -rf /opt/.venv
fi
rm -f /install/.sickgear.lock
