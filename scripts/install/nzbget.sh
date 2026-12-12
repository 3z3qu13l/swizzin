#!/bin/bash
# NZBGet installer for swizzin
# Author: liara
#
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.
#
#################################################################################

# shellcheck source=sources/functions/nzbget
. /etc/swizzin/sources/functions/nzbget
# shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

function _install() {
    local u=$master
    echo_progress_start "Installing nzbget for $u"
    if ! (cd / && runuser -u "$u" -- sh "$nzbget_installer" --destdir /home/$u/nzbget) >> $log 2>&1; then
        echo_error "The nzbget installer failed for $u, see $log"
        return 1
    fi
    . /etc/swizzin/sources/functions/ssl
    create_self_ssl $u
    (cd / && runuser -u "$u" -- sed -i -e "s/SecureControl=no/SecureControl=yes/g" -e "s/SecureCert=/SecureCert=\/home\/$u\/.ssl\/$u-self-signed.crt/g" -e "s/SecureKey=/SecureKey=\/home\/$u\/.ssl\/$u-self-signed.key/g" /home/$u/nzbget/nzbget.conf)
    # the home private first: nzbget.conf keeps the password in clear
    _home_private "$u" >> "$log" 2>&1
    # NZBGet's published default login (nzbget/tegbzn6789) would let anyone in
    if ! nzbget_new_login "$u"; then
        echo_error "NZBGet is not started: its login could not be set (see $log)"
        return 1
    fi
    echo_progress_done "Nzbget installed for $u"

    if [[ -f /install/.nginx.lock ]]; then
        echo_progress_start "Configuring nginx"
        bash /usr/local/bin/swizzin/nginx/nzbget.sh || return 1
        systemctl reload nginx
        echo_progress_done
    else
        echo_info "Nzbget will run on port 6789"
    fi
    echo_info "NZBGet's login is ${master} and a random password, ControlPassword in ~/nzbget/nzbget.conf (readable by ${master} and root only): enter both in the NZBGet download client of Sonarr, Radarr, Prowlarr or nzbhydra. Do not change it in NZBGet's Settings > Security: nginx would keep sending the old one (if done, run . /etc/swizzin/sources/globals.sh; bash /etc/swizzin/scripts/nginx/nzbget.sh && nginx -t && systemctl reload nginx)"

    echo_progress_start "Enabling nzbget"
    systemctl enable -q nzbget@$u 2>&1 | tee -a $log
    systemctl start nzbget@$u
    echo_progress_done
}

function _cleanup() {
    rm -rf "$nzbget_dir"
}

master=$(_get_master_username)
tmp_exec

_download
_service
_install || {
    _cleanup
    exit 1
}
_cleanup
echo_success "Nzbget installed"
touch /install/.nzbget.lock
