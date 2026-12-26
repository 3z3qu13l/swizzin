#!/bin/bash
#
# Mylar installer
# Author: Brett
# Copyright (C) 2021 Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python
#shellcheck source=sources/functions/mylar
. /etc/swizzin/sources/functions/mylar

http_port="9645"
master=$(_get_master_username)

apt_install python3-dev python3-venv libsqlite3-dev
python3_venv "${master}" mylar

_mylar_latest
_download_latest
echo_progress_start "Installing Mylar's Python packages"
python3_app_packages mylar /opt/mylar.new || {
    echo_error "Mylar's Python packages failed to install, see ${log}"
    exit 1
}
echo_progress_done
# a leftover of an earlier install holds only code: Mylar's data is in the master's home
rm -rf /opt/mylar
mv /opt/mylar.new /opt/mylar || {
    echo_error "Could not move Mylar to /opt/mylar"
    exit 1
}

echo_progress_start "Configuring Mylar"
_as_user "${master}" mkdir -p "/home/${master}/.config/mylar/" || {
    echo_error "Could not create Mylar's config folder for ${master}"
    exit 1
}
_keep_user_conf "${master}" "/home/${master}/.config/mylar/config.ini" http_port http_host http_root authentication enable_https << EOF || exit 1
[Interface]
http_port = ${http_port}
http_host = 0.0.0.0
http_root = /
enable_https = 0
authentication = 0
EOF
# behind nginx too: other local accounts reach 127.0.0.1 without going through it
mylar_set_login "${master}" "$(_get_user_password "${master}")" || install_no_login mylar Mylar mylar
echo_progress_done

if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Configuring nginx"
    bash /etc/swizzin/scripts/nginx/mylar.sh || exit 1
    systemctl reload -q nginx
    echo_progress_done
    echo_info "Mylar is now running on /mylar"
else
    echo_warn_open Mylar "http://<your server>:${http_port}"
fi

echo_progress_start "Installing systemd service"
_service
systemctl -q daemon-reload
systemctl enable -q --now mylar >> "${log}" 2>&1
app_must_start Mylar mylar wait_http "http://127.0.0.1:${http_port}/" 300
echo_progress_done "Mylar started"
echo_success "Mylar installed"
touch /install/.mylar.lock
