#!/bin/bash
#
# Swizzin :: Shellinabox installer
# Author: liara
#
# Copyright (C) 2017 Swizzin
# Licensed under GNU General Public License v3.0 GPL-3
#################################################################################

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

# the package starts it on every address: no other machine reaches it until it has its settings
firststart_offline shellinabox
apt_install shellinabox

echo_progress_start "Configuring shellinabox"
# shellcheck disable=SC2154 # log is exported by globals.sh
systemctl stop shellinabox >> "$log" 2>&1
rm -rf /etc/init.d/shellinabox

cat > /etc/systemd/system/shellinabox.service << SIAB
[Unit]
Description=Shell in a Box service
After=sshd.service

[Service]
# keys-visible: a login shell, which opens the user's whole home
# no-sandbox: a login shell, sudo included
User=root
Type=forking
EnvironmentFile=/etc/default/shellinabox
ExecStart=/usr/bin/shellinaboxd -q --background=/var/run/shellinaboxd.pid -c /var/lib/shellinabox -p 4200 -u shellinabox -g shellinabox \$SHELLINABOX_ARGS
ExecReload=/bin/kill -HUP \$MAINPID
KillMode=process
Restart=on-abort

[Install]
WantedBy=multi-user.target
SIAB

systemctl daemon-reload -q
systemctl enable -q shellinabox 2>&1 | tee -a "$log"
echo_progress_done "Configured"

# before the start: nginx/shellinabox.sh puts it on 127.0.0.1 only, and only restarts it when it already runs
if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Configuring nginx"
    bash /etc/swizzin/scripts/nginx/shellinabox.sh || exit 1
    systemctl reload nginx
    echo_progress_done
fi

echo_progress_start "Starting shellinabox"
systemctl start shellinabox >> "$log" 2>&1
firststart_online shellinabox
app_must_start "Shell In A Box" shellinabox unit_stays_up shellinabox
echo_progress_done "Started"

if [[ ! -f /install/.nginx.lock ]]; then
    if grep -q '^SHELLINABOX_ARGS=".*--localhost-only' /etc/default/shellinabox 2> /dev/null; then
        echo_info "Shellinabox only answers this server, on 127.0.0.1:4200: remove --localhost-only from SHELLINABOX_ARGS in /etc/default/shellinabox to reach it on port 4200"
    else
        echo_warn_open "Shell In A Box" "https://<your server>:4200"
        echo_warn "Its login prompt takes the server's accounts directly, outside of sshd's rules (AllowUsers, PermitRootLogin, keys only)"
    fi
fi

echo_success "Shellinabox installed"
touch /install/.shellinabox.lock
