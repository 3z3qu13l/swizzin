#!/bin/bash
# Medusa Uninstaller for Swizzin
# Author: liara

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python

remove_unit medusa

rm /etc/nginx/apps/medusa.conf > /dev/null 2>&1
nginx_reload
# its settings, shows and history stay in its folder unless the master asks; MEDUSA_PURGE=yes answers without a question
if ask_purge medusa "Delete Medusa's settings, shows and history in /opt/medusa?"; then
    rm_owned_dir /opt/medusa
else
    echo_info "Medusa stays in /opt/medusa, its settings, shows and history included: a new install uses them again"
fi
python3_venv_remove medusa

rm /install/.medusa.lock
