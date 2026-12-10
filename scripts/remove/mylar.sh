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
mylar_owner=$(swizdb get mylar/owner)
[[ -n $mylar_owner ]] && _as_user "$mylar_owner" rm -rf "/home/${mylar_owner}/.config/mylar" 2>> "$log"

swizdb clear mylar/owner

if [[ -f /install/.nginx.lock ]]; then
    rm_if_exists /etc/nginx/apps/mylar.conf
    systemctl -q reload nginx.service
fi
