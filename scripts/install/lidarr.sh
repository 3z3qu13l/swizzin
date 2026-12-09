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

#shellcheck source=sources/functions/servarr
. /etc/swizzin/sources/functions/servarr

if ! LIDARR_OWNER=$(servarr_owner lidarr "$LIDARR_OWNER"); then
    echo_info "Setting Lidarr owner = $LIDARR_OWNER"
    swizdb set "lidarr/owner" "$LIDARR_OWNER"
fi

_lidarr_install() {
    user="$LIDARR_OWNER"
    apt_install mediainfo sqlite3 libchromaprint-tools python3

    echo_progress_start "Downloading release archive"

    urlbase="https://lidarr.servarr.com/v1/update/master/updatefile?os=linux&runtime=netcore"
    dlurl=$(servarr_url "$urlbase") || exit 1

    if ! curl "$dlurl" -L -o /tmp/lidarr.tar.gz >> "$log" 2>&1; then
        echo_error "Download failed, exiting"
        exit 1
    fi
    echo_progress_done "Archive downloaded"

    echo_progress_start "Extracting archive"
    tar xfv /tmp/lidarr.tar.gz --directory /opt/ --no-same-owner >> $log 2>&1 || {
        echo_error "Failed to extract"
        exit 1
    }
    rm -rf /tmp/lidarr.tar.gz
    chown -R "${user}": /opt/Lidarr
    echo_progress_done "Archive extracted"
}

config() {

    echo_progress_start "Creating configuration and service files"
    if [[ ! -d /home/${user}/.config/Lidarr/ ]]; then mkdir -p "/home/${user}/.config/Lidarr/"; fi
    cat > "/home/${user}/.config/Lidarr/config.xml" << LID
<Config>
  <Port>8686</Port>
  <UrlBase>lidarr</UrlBase>
  <BindAddress>*</BindAddress>
  <EnableSsl>False</EnableSsl>
  <LogLevel>Info</LogLevel>
  <LaunchBrowser>False</LaunchBrowser>
</Config>
LID
    mkdir -p /home/"${user}"/.tmp
    chown -R "${user}": "/home/${user}/.tmp"
    chown -R "${user}": "/home/${user}/.config"
}
_lidarr_systemd() {
    cat > /etc/systemd/system/lidarr.service << LID
[Unit]
Description=Lidarr
After=syslog.target network.target

[Service]
Type=simple
User=${user}
Group=${user}
Environment="TMPDIR=/home/${user}/.tmp"
ExecStart=/opt/Lidarr/Lidarr -nobrowser -data=/home/${user}/.config/Lidarr/
Restart=on-failure

[Install]
WantedBy=multi-user.target
LID
    echo_progress_done "Services configured"
}

_lidarr_nginx() {
    # its first start creates the database the login is written to
    if ! timeout 30 bash -c -- "while ! curl -sIL http://127.0.0.1:8686 >> \"$log\" 2>&1; do sleep 2; done"; then
        echo_warn "Lidarr did not answer within 30 seconds"
    fi
    if [[ -f /install/.nginx.lock ]]; then
        echo_progress_start "Configuring nginx"
        bash /usr/local/bin/swizzin/nginx/lidarr.sh
        systemctl reload nginx
        echo_progress_done "Nginx configured"
    else
        echo_info "Lidarr will run on port 8686"
        # on every address without nginx: its own login is the only one
        master=$(_get_master_username)
        servarr_login_on lidarr "$master" "$(_get_user_password "$master")" ||
            echo_warn "Lidarr has no login of its own (see $log): anyone reaching port 8686 can use it. Set one in its Settings > General"
    fi
}

_lidarr_install
config
_lidarr_systemd

# before nginx: its first start creates the database the login is written to
echo_progress_start "Enabling auto-start and executing Lidarr"
systemctl enable -q --now lidarr
echo_progress_done

_lidarr_nginx

echo_success "Lidarr installed"

touch /install/.lidarr.lock
