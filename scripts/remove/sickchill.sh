#!/bin/bash
#
# Uninstaller for sickchill
#
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python

remove_unit sickchill
# its settings, shows and history stay in its folder unless the master asks; SICKCHILL_PURGE=yes answers without a question
if ask_purge sickchill "Delete SickChill's settings, shows and history in /opt/sickchill?"; then
    rm_owned_dir /opt/sickchill
else
    echo_info "SickChill stays in /opt/sickchill, its settings, shows and history included: a new install uses them again"
fi
python3_venv_remove sickchill
rm /etc/nginx/apps/sickchill.conf > /dev/null 2>&1
nginx_reload
rm -f /install/.sickchill.lock
