#!/bin/bash
# radarr v3 installer
# Flying sauasges for swizzin 2020

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/servarr
. /etc/swizzin/sources/functions/servarr

_install_radarr() {
    apt_install curl mediainfo sqlite3 python3

    radarrConfDir="/home/$RADARR_OWNER/.config/Radarr"
    mkdir -p "$radarrConfDir"
    chown -R "$RADARR_OWNER":"$RADARR_OWNER" /home/"$RADARR_OWNER"/.config

    echo_progress_start "Downloading release archive"
    dlurl=$(servarr_url "https://radarr.servarr.com/v1/update/master/updatefile?os=linux&runtime=netcore") || exit 1

    if ! curl "$dlurl" -L -o /tmp/Radarr.tar.gz >> "$log" 2>&1; then
        echo_error "Download failed, exiting"
        exit 1
    fi
    echo_progress_done "Archive downloaded"

    echo_progress_start "Extracting archive"
    tar -xvf /tmp/Radarr.tar.gz -C /opt --no-same-owner >> "$log" 2>&1
    echo_progress_done "Archive extracted"

    touch /install/.radarr.lock

    echo_progress_start "Installing Systemd service"
    cat > /etc/systemd/system/radarr.service << EOF
[Unit]
Description=Radarr Daemon
After=syslog.target network.target

[Service]
# Change the user and group variables here.
User=${RADARR_OWNER}
Group=${RADARR_OWNER}

Type=simple

# Change the path to Radarr here if it is in a different location for you.
ExecStart=/opt/Radarr/Radarr -nobrowser -data=/home/$RADARR_OWNER/.config/Radarr/
TimeoutStopSec=20
KillMode=process
Restart=on-failure

# These lines optionally isolate (sandbox) Radarr from the rest of the system.
# Make sure to add any paths it might use to the list below (space-separated).
#ReadWritePaths=/opt/Radarr /path/to/movies/folder
#ProtectSystem=strict
#PrivateDevices=true
#ProtectHome=true

[Install]
WantedBy=multi-user.target
EOF
    chown -R "$RADARR_OWNER":"$RADARR_OWNER" /opt/Radarr
    systemctl -q daemon-reload
    systemctl enable --now -q radarr
    sleep 1
    echo_progress_done "Radarr service installed and enabled"

    if [[ -f $radarrConfDir/update_required ]]; then
        echo_progress_start "Radarr is installing an internal upgrade..."
        while [[ -f $radarrConfDir/update_required ]]; do
            sleep 1
            echo_log_only "Upgrade file is still here"
        done
        echo_progress_done "Upgrade finished"
    fi

}

_nginx_radarr() {
    # its first start creates the database the login is written to
    if ! timeout 30 bash -c -- "while ! curl -sIL http://127.0.0.1:7878 >> \"$log\" 2>&1; do sleep 2; done"; then
        echo_warn "Radarr did not answer within 30 seconds"
    fi
    if [[ -f /install/.nginx.lock ]]; then
        echo_progress_start "Installing nginx configuration"
        bash /usr/local/bin/swizzin/nginx/radarr.sh
        systemctl -q reload nginx
        echo_progress_done "Nginx configured"
    else
        echo_info "Radarr will be available on port 7878"
        # on every address without nginx: its own login is the only one
        master=$(_get_master_username)
        servarr_login_on radarr "$master" "$(_get_user_password "$master")" ||
            echo_warn "Radarr has no login of its own (see $log): anyone reaching port 7878 can use it. Set one in its Settings > General"
    fi
}

# radarrOwner: the name this variable had before
RADARR_OWNER=${RADARR_OWNER:-$radarrOwner}
if ! RADARR_OWNER=$(servarr_owner radarr "$RADARR_OWNER"); then
    echo_info "Setting Radarr owner = $RADARR_OWNER"
    swizdb set "radarr/owner" "$RADARR_OWNER"
fi

_install_radarr
_nginx_radarr

if [[ -f /install/.ombi.lock ]]; then
    echo_info "Please adjust your Ombi setup accordingly"
fi

if [[ -f /install/.tautulli.lock ]]; then
    echo_info "Please adjust your Tautulli setup accordingly"
fi

if [[ -f /install/.bazarr.lock ]]; then
    echo_info "Please adjust your Bazarr setup accordingly"
fi

echo_success "Radarr installed"
