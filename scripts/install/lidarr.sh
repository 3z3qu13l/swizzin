#!/bin/bash

# Lidarr installer for swizzin
# Author: liara
# Copyright (C) 2019 Swizzin
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/servarr
. /etc/swizzin/sources/functions/servarr

servarr_config_dir lidarr || exit 1
user=$(_get_master_username)

_lidarr_install() {
    apt_install curl mediainfo sqlite3 libchromaprint-tools python3

    echo_progress_start "Downloading release archive"

    urlbase="https://lidarr.servarr.com/v1/update/master/updatefile?os=linux&runtime=netcore"
    dlurl=$(servarr_url "$urlbase") || exit 1

    archive=$(mktemp) || exit 1
    tmp_cleanup_add "$archive"
    if ! curl -fL "$dlurl" -o "$archive" >> "$log" 2>&1; then
        echo_error "Download failed, exiting"
        exit 1
    fi
    echo_progress_done "Archive downloaded"

    echo_progress_start "Extracting archive"
    tar xfv "$archive" --directory /opt/ --no-same-owner >> $log 2>&1 || {
        echo_error "Failed to extract"
        exit 1
    }
    chown -R "${user}": /opt/Lidarr
    echo_progress_done "Archive extracted"
}

_lidarr_systemd() {
    echo_progress_start "Installing Systemd service"
    cat > /etc/systemd/system/lidarr.service << LID
[Unit]
Description=Lidarr Daemon
After=syslog.target network.target

[Service]
# Change the user and group variables here.
User=${user}
Group=${user}

Type=simple

# Change the path to Lidarr here if it is in a different location for you.
ExecStart=/opt/Lidarr/Lidarr -nobrowser -data=/home/${user}/.config/Lidarr
TimeoutStopSec=20
KillMode=process
Restart=on-failure

# These lines optionally isolate (sandbox) Lidarr from the rest of the system.
# Make sure to add any paths it might use to the list below (space-separated).
#ReadWritePaths=/opt/Lidarr /path/to/media/folder
#ProtectSystem=strict
#PrivateDevices=true
#ProtectHome=true

[Install]
WantedBy=multi-user.target
LID
    systemctl -q daemon-reload
    echo_progress_done "Lidarr service installed"
}

_lidarr_nginx() {
    # its first start creates the database the login is written to
    if ! timeout 30 bash -c -- "while ! curl -sIL http://127.0.0.1:8686 >> \"$log\" 2>&1; do sleep 2; done"; then
        echo_error "The Lidarr web server has taken longer than 30 seconds to start."
        exit 1
    fi
    if [[ -f /install/.nginx.lock ]]; then
        echo_progress_start "Configuring nginx"
        bash /usr/local/bin/swizzin/nginx/lidarr.sh
        systemctl reload nginx
        echo_progress_done "Nginx configured"
    else
        echo_info "Lidarr will run on port 8686"
        # on every address without nginx: its own login, the master's, is the only one
        servarr_login_on lidarr "$user" "$(_get_user_password "$user")" ||
            echo_warn "Lidarr has no login of its own (see $log): anyone reaching port 8686 can use it. Set one in its Settings > General"
    fi
}

_lidarr_install
_lidarr_systemd

# before nginx: its first start creates the database the login is written to
echo_progress_start "Enabling auto-start and executing Lidarr"
systemctl enable -q --now lidarr
echo_progress_done

_lidarr_nginx

echo_success "Lidarr installed"

touch /install/.lidarr.lock
