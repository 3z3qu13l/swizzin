#!/bin/bash
#
# [Swizzin :: Install Emby package]
#
# Author: liara
#
# swizzin Copyright (C) 2019 swizzin.ltd
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

disable_rival_apps emby jellyfin

echo_progress_start "Downloading emby installer"
current=$(github_latest_version MediaBrowser/Emby.Releases) || {
    echo_error "Failed to query GitHub for the latest Emby version"
    exit 1
}
archive=$(mktemp) || exit 1
tmp_cleanup_add "$archive"
url="https://github.com/MediaBrowser/Emby.Releases/releases/download/${current}/emby-server-deb_${current}_$(_os_arch).deb"
wget --timeout=30 --tries=3 -O "$archive" "$url" >> "$log" 2>&1 || {
    echo_error "Failed to download"
    exit 1
}
release_digest_ok "$archive" "$url" || {
    echo_error "The Emby download did not pass its sha256 check, see $log"
    exit 1
}
echo_progress_done "Installer downloaded"

echo_progress_start "Installing emby package"
# before its first start: an admin found later, unless swizdb already says so, comes from an earlier install
grep -qs '<IsStartupWizardCompleted>true</IsStartupWizardCompleted>' /var/lib/emby/config/system.xml || swizdb set emby/new yes
# the package starts it: its wizard answers no other machine or local account until the master is its admin
firststart_offline emby-server 8096 8920
dpkg -i "$archive" >> "$log" 2>&1 || {
    echo_error "Failed to install package"
    exit 1
}
echo_progress_done "Emby package installed"

echo_progress_start "Starting Emby"
# start, not restart: the package has just started it, and a stop during a first start can end in a kill (#372).
# Enabled too: a failed earlier run disabled it
systemctl enable -q --now emby-server > /dev/null 2>&1
echo_progress_done
#shellcheck source=sources/functions/emby
. /etc/swizzin/sources/functions/emby
emby_finish_wizard || install_no_login emby-server Emby emby
# after the wizard: /emby/ has no site password, and nginx reaches Emby from 127.0.0.1
if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Setting up Emby nginx configuration"
    bash /etc/swizzin/scripts/nginx/emby.sh || exit 1
    systemctl reload nginx
    # now, not at the end of box install: Emby goes on the network below, and other apps may install after it
    #shellcheck source=sources/functions/localguard
    . /etc/swizzin/sources/functions/localguard
    # shellcheck disable=SC2119 # its arguments are optional, none needed here
    local_guard_update
    echo_progress_done
else
    # data kept from an install behind nginx would still refuse every other machine
    if grep -qs '<EnableRemoteAccess>false</EnableRemoteAccess>' /var/lib/emby/config/system.xml; then
        emby_remote_filter on || echo_warn "Emby refuses every machine but this server: turn on \"Allow remote connections to this Emby Server\" in its Network settings"
    fi
    echo_info "Emby will run on port 8096"
fi
firststart_online emby-server
app_must_start Emby emby-server wait_http http://127.0.0.1:8096/emby/System/Info/Public 300 -f
touch /install/.emby.lock
echo_success "Emby installed"
echo_info "Emby reads none of your folders yet. For each library folder, run: box media-access emby <folder>"
