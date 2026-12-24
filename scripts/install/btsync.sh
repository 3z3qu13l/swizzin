#!/bin/bash
#
# [Quick Box :: Install Resilio Sync (BTSync) package]
#
# LOCAL REPOS
# Local _ packages   :   /etc/QuickBox/packages
# Author             :   QuickBox.IO | JMSolo
# URL                :   https://quickbox.io
#
# QuickBox Copyright (C) 2017 QuickBox.io
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.
#
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/btsync
. /etc/swizzin/sources/functions/btsync
MASTER=$(_get_master_username)
# _get_user_password prints nothing without a password file for the master: never an open web UI
pass=$(_get_user_password "$MASTER")
if [[ -z $pass ]]; then
    echo_error "No password found for ${MASTER}: Resilio Sync's web UI would have no login"
    exit 1
fi
BTSYNCIP=$(btsync_public_ip)

function _installBTSync1() {
    apt_key_install https://linux-packages.resilio.com/resilio-sync/key.asc /usr/share/keyrings/btsync-archive-keyring.gpg || {
        echo_error "The Resilio Sync signing key could not be downloaded"
        exit 1
    }
    echo "deb [signed-by=/usr/share/keyrings/btsync-archive-keyring.gpg] https://linux-packages.resilio.com/resilio-sync/deb resilio-sync non-free" > /etc/apt/sources.list.d/btsync.list
    apt_pin_origin btsync linux-packages.resilio.com resilio-sync
    apt_update
}

function _installBTSync3() {
    _as_user "${MASTER}" mkdir -p /home/"${MASTER}"/.config/resilio-sync/storage/ || {
        echo_error "Could not create Resilio Sync's storage folder for ${MASTER}"
        exit 1
    }
    apt_install resilio-sync
}
function _installBTSync4() {
    _as_user "${MASTER}" mkdir -p /home/"${MASTER}"/sync_folder || {
        echo_error "Could not create /home/${MASTER}/sync_folder"
        exit 1
    }
    _as_user "${MASTER}" chmod 2775 "/home/${MASTER}/sync_folder"
}
function _installBTSync5() {
    local listen="${BTSYNCIP}:${btsync_port}"
    # behind nginx from its first start, on a local port nginx/btsync.sh keeps: it only moves a Resilio Sync
    # installed before nginx
    [[ -f /install/.nginx.lock ]] && listen="127.0.0.1:$(port 10001 32001)"
    # send_statistics: no anonymous usage statistics to Resilio
    cat > /etc/resilio-sync/config.json << RSCONF
{
    "listening_port" : 0,
    "storage_path" : "/home/${MASTER}/.config/resilio-sync/",
    "pid_file" : "/var/run/resilio-sync/sync.pid",
    "send_statistics" : false,

    "webui" :
    {
        "listen" : "${listen}"
    }
}
RSCONF
    cp -a /lib/systemd/system/resilio-sync.service /etc/systemd/system/
    sed -i "s/=rslsync/=${MASTER}/g" /etc/systemd/system/resilio-sync.service
    sed -i "s/rslsync:rslsync/${MASTER}:${MASTER}/g" /etc/systemd/system/resilio-sync.service
    sed -i '/^\[Service\]$/a NoNewPrivileges=yes' /etc/systemd/system/resilio-sync.service
    # not its ExecStartPre=: the package's unit runs those as root (PermissionsStartOnly), which never writes in a home
    sed -i "/^\[Service\]$/a $(unit_hide_keys "$MASTER" | grep '^InaccessiblePaths=')" /etc/systemd/system/resilio-sync.service
    systemctl daemon-reload
    # without a login, whoever opens the web UI first takes the instance
    btsync_set_login "$MASTER" "$pass" || {
        echo_error "Could not set Resilio Sync's web UI login (see $log)"
        exit 1
    }
}
function _installBTSync6() {
    local listen
    systemctl enable -q resilio-sync 2>&1 | tee -a "$log"
    systemctl start resilio-sync >> "$log" 2>&1
    systemctl restart resilio-sync >> "$log" 2>&1
    # its web UI only answers https, where config.json has it listen
    listen=$(btsync_listen)
    if ! wait_http "$(local_url https "${listen%:*}" "${listen##*:}")gui/" 300 -k; then
        echo_error "Resilio Sync did not start (journalctl -u resilio-sync)"
        exit 1
    fi
    touch /install/.btsync.lock
}

echo_progress_start "Installing btsync keys and sources"
_installBTSync1
echo_progress_done "Keys and sources added"

echo_progress_start "Installing btsync"
_installBTSync3
echo_progress_done "Installed"

echo_progress_start "Setting up btsync permissions"
_installBTSync4
echo_progress_done

echo_progress_start "Setting up btsync configurations"
_installBTSync5
echo_progress_done "Configured"

echo_progress_start "Starting btsync"
_installBTSync6
echo_progress_done "Started"

if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Configuring nginx"
    bash /etc/swizzin/scripts/nginx/btsync.sh || exit 1
    systemctl reload nginx
    echo_progress_done "Nginx configured"
    echo_info "Resilio Sync's web UI is on https://<your server>:${btsync_port}/gui/, with the login of ${MASTER}"
else
    echo_info "Resilio Sync's web UI is on https://${BTSYNCIP}:${btsync_port}/gui/ (a self-signed certificate: accept the browser warning), with the login of ${MASTER}"
fi
echo_success "BTSync installed"
