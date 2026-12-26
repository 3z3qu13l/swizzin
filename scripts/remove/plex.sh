#!/bin/bash
#
# [Quick Box :: Remove plexmediaserver package]
#
# LOCAL REPOS
# Local _ packages   :   /etc/QuickBox/packages
# Author             :   QuickBox.IO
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

function _removePlex() {
    # disabled first: apt remove, unlike purge, leaves its start link
    # shellcheck disable=SC2154 # log is exported by globals.sh
    systemctl disable -q --now plexmediaserver.service >> "$log" 2>&1
    apt_remove plexmediaserver
    if [[ $(dpkg-query -W -f='${db:Status-Status}' plexmediaserver 2> /dev/null) == installed ]]; then
        echo_error "plexmediaserver could not be removed, see $log"
        exit 1
    fi
    # before the purge: it may delete the account, and its entries would stay under its uid, for the next account to
    # get it
    _media_access_drop plex >> "$log" 2>&1
    apt_repo_remove plex /usr/share/keyrings/plexmediaserver.v2.gpg /etc/apt/sources.list.d/plex.list
    # the older names install/plex.sh also clears
    rm -f /etc/apt/sources.list.d/plexmediaserver.list /etc/apt/sources.list.d/plexmediaserver.sources
    rm -f /etc/systemd/system/plexmediaserver.service
    # left by an install that did not finish: a Plex installed by hand would answer nobody
    firststart_drop plexmediaserver
    systemctl daemon-reload -q
    rm -rf /usr/lib/plexmediaserver
    rm /etc/default/plexmediaserver > /dev/null 2>&1
    # its library database, metadata and settings stay, with the account that owns them, unless the master asks;
    # PLEX_PURGE=yes answers without a question
    if ask_purge plex "Delete Plex's library database, metadata and settings in /var/lib/plexmediaserver?"; then
        dpkg --purge plexmediaserver >> "$log" 2>&1
        rm -rf /var/lib/plexmediaserver
        userdel plex > /dev/null 2>&1
    else
        echo_info "Plex's library and settings stay in /var/lib/plexmediaserver: a new install uses them again, still claimed"
    fi
    rm /install/.plex.lock
}

_removePlex
