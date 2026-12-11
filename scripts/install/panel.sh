#!/bin/bash
# swizzin dashboard installer
# Author: liara
# Copyright (C) 2020 Swizzin
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.
#
#! /bin/bash

if [[ ! -f /install/.nginx.lock ]]; then
    echo_warn "This package requires nginx to be installed!"
    if ask "Install nginx?" Y; then
        bash /usr/local/bin/swizzin/install/nginx.sh
    else
        exit 1
    fi
fi

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python
#shellcheck source=sources/functions/panel
. /etc/swizzin/sources/functions/panel

master=$(_get_master_username)

useradd -r swizzin -s /usr/sbin/nologin > /dev/null 2>&1

apt_install python3-pip python3-venv acl
python3_venv swizzin swizzin

echo_progress_start "Cloning panel"
git clone https://github.com/swizzin/swizzin_dashboard.git /opt/swizzin >> ${log} 2>&1
# before pip, which reads requirements.txt as swizzin
chown -R swizzin: /opt/swizzin
echo_progress_done "Panel cloned"

echo_progress_start "Installing python dependencies"
python3_venv_run swizzin pip install --upgrade pip wheel >> ${log} 2>&1
python3_venv_run swizzin pip install -r /opt/swizzin/requirements.txt >> ${log} 2>&1 || {
    echo_error "The panel's python dependencies failed to install, see ${log}"
    exit 1
}
echo_progress_done

echo_progress_start "Setting permissions"
for u in $(_get_user_list); do
    _home_acl "$u" >> ${log} 2>&1 || echo_warn "Could not let the panel cross /home/$u, its disk stats may miss mounts inside it"
done
# the panel checks logins against /etc/htpasswd, which only root and nginx can read
setfacl -m u:swizzin:r /etc/htpasswd
echo_progress_done

echo_progress_start "Configuring panel"
if [[ -f /install/.deluge.lock ]]; then
    touch /install/.delugeweb.lock
fi

if [[ $master == $(id -nu 1000) ]]; then
    :
else
    echo "ADMIN_USER = '$master'" >> /opt/swizzin/swizzin.cfg
fi
echo_progress_done

# Checking nginx existence is the first thing that happens in the script
echo_progress_start "Configuring nginx"
bash /usr/local/bin/swizzin/nginx/panel.sh
systemctl reload nginx
echo_progress_done

echo_progress_start "Installing systemd service"
cat > /etc/systemd/system/panel.service << EOS
[Unit]
Description=swizzin panel service
After=nginx.service

[Service]
Type=simple
User=swizzin

ExecStart=/opt/.venv/swizzin/bin/python swizzin.py
WorkingDirectory=/opt/swizzin
Restart=on-failure
TimeoutStopSec=300

[Install]
WantedBy=multi-user.target
EOS

panel_sudoers || exit 1

systemctl enable -q --now panel >> ${log} 2>&1
echo_progress_done "Panel started"

echo_success "Panel installed"
touch /install/.panel.lock
