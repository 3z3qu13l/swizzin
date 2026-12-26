#!/bin/bash
#
# [Swizzin :: Install Deluge package]
# Author: liara
#
# Copyright (C) 2017 Swizzin
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.
#
#################################################################################

#shellcheck source=sources/functions/deluge
. /etc/swizzin/sources/functions/deluge
#shellcheck source=sources/functions/libtorrent
. /etc/swizzin/sources/functions/libtorrent
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/fpm
. /etc/swizzin/sources/functions/fpm
#shellcheck source=sources/functions/localguard
. /etc/swizzin/sources/functions/localguard

mapfile -t users < <(_get_user_list)
ip=$(ip route get 1 | sed -n 's/^.*src \([0-9.]*\) .*$/\1/p')

if [[ -n $1 ]]; then
    users=("$1")
    _dconf || exit 1
    # box adduser starts it next: only its owner, nginx and root reach its web and daemon ports from then on
    local_guard_update
    if [[ -f /install/.nginx.lock ]]; then
        bash /etc/swizzin/scripts/nginx/deluge.sh "$1" || exit 1
        systemctl reload nginx
    fi
    exit 0
fi

whiptail_deluge

case $DELUGE_VERSION in
    [Rr][Ee][Pp][Oo])
        apt_install_deluge
        ;;
    *)
        libtorrent_record_repo_packages deluge
        deluge_version_info
        install_fpm

        if ! skip_libtorrent_deluge; then
            check_swap_on
            echo_progress_start "Building libtorrent-rasterbar"
            build_libtorrent_deluge
            echo_progress_done "Libtorrent-rasterbar installed"
            check_swap_off
        fi

        build_deluge
        cleanup_repo_libtorrent
        ;;
esac
_dconf
# before their first start: only its owner, nginx and root reach each user's web and daemon ports
local_guard_update deluge
_dservice
# the master's web interface, over https when its web.conf says so
master=$(_get_master_username)
scheme=http
_as_user "$master" grep -qP '"https":\s*true' "/home/${master}/.config/deluge/web.conf" && scheme=https
if ! wait_http "${scheme}://127.0.0.1:$(_as_user "$master" grep -oP '"port":\s*\K[0-9]+' "/home/${master}/.config/deluge/web.conf" | head -n 1)/" 300 -k; then
    echo_error "Deluge did not start (journalctl -u deluge-web@${master})"
    exit 1
fi

touch /install/.deluge.lock
touch /install/.delugeweb.lock
echo_success "Deluge installed"
