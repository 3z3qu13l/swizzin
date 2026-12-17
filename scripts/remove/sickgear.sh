#!/bin/bash
#
# Uninstaller for SickGear
#
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python

remove_unit sickgear
rm -f /etc/nginx/apps/sickgear.conf
nginx_reload
# its settings, shows and history stay in its folder unless the master asks; SICKGEAR_PURGE=yes answers without a question
if ask_purge sickgear "Delete SickGear's settings, shows and history in /opt/sickgear?"; then
    rm_owned_dir /opt/sickgear
else
    echo_info "SickGear stays in /opt/sickgear, its settings, shows and history included: a new install uses them again"
fi
python3_venv_remove sickgear
rm -f /install/.sickgear.lock
