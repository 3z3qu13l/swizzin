#!/bin/bash
# Mylar installer for Swizzin
# Author: Brett
# Copyright (C) 2021 Swizzin
#

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

remove_unit mylar

rm_if_exists /opt/mylar
rm_if_exists /opt/.venv/mylar
rm_if_exists /install/.mylar.lock
master=$(_get_master_username)
rm_as_user "$master" "/home/${master}/.config/mylar"

if [[ -f /install/.nginx.lock ]]; then
    rm_if_exists /etc/nginx/apps/mylar.conf
    systemctl -q reload nginx.service
fi
