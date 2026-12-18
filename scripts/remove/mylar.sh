#!/bin/bash
# Mylar installer for Swizzin
# Author: Brett
# Copyright (C) 2021 Swizzin
#

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python

remove_unit mylar

rm_if_exists /opt/mylar
python3_venv_remove mylar
rm_if_exists /install/.mylar.lock
master=$(_get_master_username)
# its database and settings stay unless the master asks; MYLAR_PURGE=yes answers without a question
if ask_purge mylar "Delete Mylar's database and settings in /home/${master}/.config/mylar?"; then
    rm_as_user "$master" "/home/${master}/.config/mylar"
else
    echo_info "Mylar's data stays in /home/${master}/.config/mylar: a new install keeps its database, but writes a new config.ini"
fi

if [[ -f /install/.nginx.lock ]]; then
    rm_if_exists /etc/nginx/apps/mylar.conf
    systemctl -q reload nginx.service
fi
