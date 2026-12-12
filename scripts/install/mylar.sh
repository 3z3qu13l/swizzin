#!/bin/bash
#
# Mylar installer
# Author: Brett
# Copyright (C) 2021 Swizzin

#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python
#shellcheck source=sources/functions/mylar
. /etc/swizzin/sources/functions/mylar

http_port="9645"
mylar_owner="${mylar_owner:-$(_get_master_username)}"
# nginx asks for the owner's password (/etc/htpasswd.d), and Mylar gets it as its login
if [[ ! -f /root/${mylar_owner}.info ]]; then
    echo_error "${mylar_owner} is not a swizzin user (box adduser): Mylar was not installed"
    exit 1
fi

echo_info "Setting Mylar owner = ${mylar_owner}"
swizdb set "mylar/owner" "${mylar_owner}"

apt_install python3-pip python3-venv libsqlite3-dev
python3_venv "${mylar_owner}" mylar

_mylar_latest
_download_latest
# a leftover of an earlier install holds only code: Mylar's data is in its owner's home
rm -rf /opt/mylar
mv "$mylar_tmp/new" /opt/mylar || {
    rm -rf "$mylar_tmp"
    echo_error "Could not move Mylar to /opt/mylar"
    exit 1
}
rm -rf "$mylar_tmp"

echo_progress_start "Configuring Mylar"
_as_user "${mylar_owner}" mkdir -p "/home/${mylar_owner}/.config/mylar/" || {
    echo_error "Could not create Mylar's config folder for ${mylar_owner}"
    exit 1
}
_as_user "${mylar_owner}" tee "/home/${mylar_owner}/.config/mylar/config.ini" > /dev/null << EOF
[Interface]
http_port = ${http_port}
http_host = 0.0.0.0
http_root = /
authentication = 0
EOF
# behind nginx too: other local accounts reach 127.0.0.1 without going through it
if ! mylar_set_login "${mylar_owner}" "$(_get_user_password "${mylar_owner}")"; then
    echo_warn "Mylar has no login of its own (see ${log}): set one in its Settings > Web Interface"
fi
echo_progress_done

if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Configuring nginx"
    bash /usr/local/bin/swizzin/nginx/mylar.sh || exit 1
    systemctl reload -q nginx
    echo_progress_done
    echo_info "Mylar is now running on /mylar"
else
    echo_info "Mylar is now running on port ${http_port}"
fi

echo_progress_start "Installing systemd service"
_service
systemctl -q daemon-reload
systemctl enable -q --now mylar >> "${log}" 2>&1
echo_progress_done "Mylar started"
echo_success "Mylar installed"
touch /install/.mylar.lock
