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
#shellcheck source=sources/functions/emby
. /etc/swizzin/sources/functions/emby
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/localguard
. /etc/swizzin/sources/functions/localguard

disable_rival_apps emby jellyfin

latest=$(github_latest_or_exit Emby MediaBrowser/Emby.Releases) || exit 1
emby_mktemp
release_fetch "Emby ${latest}" "$(emby_deb_url "$latest")" "$emby_tmp/emby.deb" digest

echo_progress_start "Installing emby package"
# before its first start: an admin found later, unless swizdb already says so, comes from an earlier install
mediabrowser_kept "$emby_xml" || swizdb set emby/new yes
# the package starts it: its wizard answers no other machine or local account until the master is its admin
firststart_offline emby-server 8096 8920
# with a Jellyfin behind nginx, only its account could answer on the port they share
! grep -qs ' 8096 ' "$local_guard_file" || local_guard_update emby
dpkg -i "$emby_tmp/emby.deb" >> "$log" 2>&1 || {
    echo_error "Failed to install package"
    exit 1
}
echo_progress_done "Emby package installed"

echo_progress_start "Starting Emby"
# start, not restart: the package has just started it, and a stop during a first start can end in a kill (#372).
# Enabled too: a failed earlier run disabled it
systemctl enable -q --now emby-server > /dev/null 2>&1
echo_progress_done
emby_finish_wizard || install_no_login emby-server Emby
# after the wizard: /emby/ has no site password, and nginx reaches Emby from 127.0.0.1
if nginx_app_setup emby Emby; then
    # now, not at the end of box install: Emby goes on the network below, and other apps may install after it
    # shellcheck disable=SC2119 # its arguments are optional, none needed here
    local_guard_update
else
    # data kept from an install behind nginx would still refuse every other machine
    if _read_owned "$emby_xml" | grep -q '<EnableRemoteAccess>false</EnableRemoteAccess>'; then
        emby_remote_filter on || echo_warn "Emby refuses every machine but this server: turn on \"Allow remote connections to this Emby Server\" in its Network settings"
    fi
    echo_info "Emby will run on port 8096"
fi
firststart_online emby-server
app_must_start Emby emby-server wait_http http://127.0.0.1:8096/emby/System/Info/Public 300 -f
touch /install/.emby.lock
echo_success "Emby installed"
echo_info "Emby reads none of your folders yet. For each library folder, run: box media-access emby <folder>"
