#!/bin/bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

rm_if_exists /etc/systemd/system/jfago.service.d
remove_unit jfago

rm_if_exists /root/.config/jfa-go
rm_if_exists /opt/jfago
userdel -rf jfago > /dev/null 2>&1

apt_remove jfa-go crudini

rm_if_exists /usr/share/keyrings/jfa-go-archive-keyring.gpg
rm_if_exists /etc/apt/sources.list.d/jfa-go.list

apt_update

if [[ -f /install/.nginx.lock ]]; then
    rm_if_exists /etc/nginx/apps/jfago.conf
    systemctl reload nginx
fi

rm_if_exists /install/.jfago.lock
