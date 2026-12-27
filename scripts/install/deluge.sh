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
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/fpm
. /etc/swizzin/sources/functions/fpm
#shellcheck source=sources/functions/localguard
. /etc/swizzin/sources/functions/localguard

mapfile -t users < <(_get_user_list)
ip=$(server_ip)

if [[ -n $1 ]]; then
    users=("$1")
    _dconf || exit 1
    # box adduser starts it next: only its owner, nginx and root reach its web and daemon ports from then on
    local_guard_update
    deluge_jail_write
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
        deluge_build
        ;;
esac
_dconf
# before their first start: only its owner, nginx and root reach each user's web and daemon ports
local_guard_update deluge
_dservice
# the master's web interface, over https when its web.conf says so
master=$(_get_master_username)
scheme=http
[[ $(deluge_setting "$master" web https) == true ]] && scheme=https
app_must_start Deluge "deluge-web@${master}" wait_http "${scheme}://127.0.0.1:$(deluge_setting "$master" web port)/" 300 -k

touch /install/.deluge.lock
touch /install/.delugeweb.lock
echo_success "Deluge installed"
