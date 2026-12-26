#!/bin/bash
#
# Mylar installer
# Author: Brett
# Copyright (C) 2021 Swizzin

#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python
#shellcheck source=sources/functions/mylar
. /etc/swizzin/sources/functions/mylar

http_port="9645"
master=$(_get_master_username)

apt_install python3-dev python3-venv libsqlite3-dev
python3_venv "${master}" mylar

mylar_fetch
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
_keep_user_conf "${master}" "/home/${master}/.config/mylar/config.ini" http_port http_host http_root +authentication enable_https << EOF || exit 1
[Interface]
http_port = ${http_port}
http_host = 0.0.0.0
http_root = /
enable_https = 0
authentication = 0
EOF
# behind nginx too: other local accounts reach 127.0.0.1 without going through it
if mylar_has_login "${master}"; then
    # a kept one: of another name, it is the admin's
    mylar_set_login "${master}" "$(_get_user_password "${master}")" own ||
        echo_warn "Mylar's login is not the master's, left as it is (see $log): through nginx, which passes the master's on, Mylar refuses everyone until both are the same"
else
    mylar_set_login "${master}" "$(_get_user_password "${master}")" || install_no_login mylar Mylar
fi
echo_progress_done

if nginx_app_setup mylar Mylar; then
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
