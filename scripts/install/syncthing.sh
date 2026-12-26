#!/bin/bash
#
# [Quick Box :: Install syncthing]
#
# LOCAL REPOS
# Local _ packages   :   /etc/QuickBox/packages
# Author             :   QuickBox.IO | liara
# URL                :   https://quickbox.io
#
# QuickBox Copyright (C) 2017 QuickBox.io
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.

MASTER=$(_get_master_username)

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/syncthing
. /etc/swizzin/sources/functions/syncthing

echo_progress_start "Adding Syncthing Repository"
syncthing_apt_source || exit 1
echo_progress_done "Repo added"
apt_update

apt_install syncthing

echo_progress_start "Configuring Syncthing & Starting"
syncthing_write_unit
# its web page has no login by default, and every local account reaches 127.0.0.1:8384: its config, with the login, is
# generated before its first start
if ! syncthing_set_login "$MASTER" "$(_get_user_password "$MASTER")"; then
    syncthing_has_login "$MASTER" || install_no_login "syncthing@${MASTER}" Syncthing syncthing
    echo_warn "Syncthing keeps the login it already has: it could not be made the master's (see $log)"
fi
syncthing_crash_reports_off "$MASTER" || echo_warn "Could not turn off Syncthing's crash reports (see $log): untick Crash Reporting Enabled in its Actions > Advanced > Options"
systemctl enable -q "syncthing@${MASTER}" 2>&1 | tee -a "$log"
systemctl start "syncthing@${MASTER}" >> "$log" 2>&1
echo_progress_done

if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Configuring nginx"
    bash /etc/swizzin/scripts/nginx/syncthing.sh || exit 1
    systemctl reload nginx
    echo_progress_done
else
    echo_info "Syncthing's web page only answers on this server (127.0.0.1:8384): install nginx to open it from elsewhere"
fi

# its web page, on 127.0.0.1:8384 (what nginx proxies to)
if ! wait_http http://127.0.0.1:8384/ 300; then
    echo_error "Syncthing did not start (journalctl -u syncthing@${MASTER})"
    exit 1
fi
touch /install/.syncthing.lock
echo_success "Syncthing installed"
