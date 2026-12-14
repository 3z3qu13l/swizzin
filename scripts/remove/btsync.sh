#!/bin/bash
#
# [Quick Box :: Remove Resilio Sync (BTSync) package]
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
MASTER=$(cut -d: -f1 < /root/.master.info)

function _removeBTSync() {
    systemctl stop -q resilio-sync
    apt_remove --purge 'resilio-sync*'
    deluser rslsync >> "${log}" 2>&1
    delgroup rslsync >> "${log}" 2>&1
    if [[ -d /home/rslsync ]]; then
        rm -rf /home/rslsync
    fi
    rm -rf /etc/systemd/system/resilio-sync.service
    systemctl daemon-reload
    rm -f /etc/apt/sources.list.d/btsync.list /usr/share/keyrings/btsync-archive-keyring.gpg
    if [[ -f $btsync_nginx_conf ]]; then
        rm -f "$btsync_nginx_conf"
        nginx_reload
    fi
    # the folder list and settings stay unless the master asks; BTSYNC_PURGE=yes answers without a question
    if [[ $BTSYNC_PURGE == yes ]] || { [[ -z $BTSYNC_PURGE ]] && ask "Delete Resilio Sync's folder list and settings in /home/${MASTER}/.config/resilio-sync?" N; }; then
        rm_as_user "$MASTER" "/home/${MASTER}/.config/resilio-sync"
    else
        echo_info "Resilio Sync's settings stay in /home/${MASTER}/.config/resilio-sync: a new install uses them again"
    fi
    # the synced files are the user's, not the program's
    if [[ -n $(find /home/${MASTER}/sync_folder -type f -print -quit 2> /dev/null) ]]; then
        echo_info "The synced files are kept in /home/${MASTER}/sync_folder"
    else
        rm_as_user "$MASTER" "/home/${MASTER}/sync_folder"
    fi
    rm /install/.btsync.lock
}

_removeBTSync
