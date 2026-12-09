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
    local failed=()
    for u in "${users[@]}"; do
        echo_progress_start "Installing nzbget for $u"
        if ! (cd / && runuser -u "$u" -- sh "$nzbget_installer" --destdir /home/$u/nzbget) >> $log 2>&1; then
            echo_error "The nzbget installer failed for $u, see $log"
            failed+=("$u")
            continue
        fi
        if [[ $u == $master ]]; then
            :
        else
            port=$(shuf -i 6000-7000 -n 1)
            secureport=$(shuf -i 6000-7000 -n 1)
            # as the user: after the chown the user owns ~/nzbget and could swap the config for a link
            (cd / && runuser -u "$u" -- sed -i -e "s/ControlPort=6789/ControlPort=${port}/g" -e "s/SecurePort=6791/SecurePort=${secureport}/g" /home/$u/nzbget/nzbget.conf)
        fi
        # every user gets its certificate, not only the last one of the list
        . /etc/swizzin/sources/functions/ssl
        create_self_ssl $u
        (cd / && runuser -u "$u" -- sed -i -e "s/SecureControl=no/SecureControl=yes/g" -e "s/SecureCert=/SecureCert=\/home\/$u\/.ssl\/$u-self-signed.crt/g" -e "s/SecureKey=/SecureKey=\/home\/$u\/.ssl\/$u-self-signed.key/g" /home/$u/nzbget/nzbget.conf)
        # the home private first: nzbget.conf keeps the password in clear
        _home_private "$u" >> "$log" 2>&1
        # a random login instead of NZBGet's published default (nzbget/tegbzn6789)
        # NZBGet's published default login would let anyone in
        if ! nzbget_new_login "$u"; then
            echo_error "NZBGet is not started for $u: its login could not be set (see $log)"
            failed+=("$u")
            continue
        fi
        echo_progress_done "Nzbget installed for $u"
    done

    if [[ -f /install/.nginx.lock ]]; then
        echo_progress_start "Configuring nginx"
        bash /usr/local/bin/swizzin/nginx/nzbget.sh
        systemctl reload nginx
        echo_progress_done
    else
        echo_info "Nzbget will run on port $port"
    fi
    echo_info "NZBGet's login is the user's name and a random password, ControlPassword in ~/nzbget/nzbget.conf (readable by that user and root only): enter both in the NZBGet download client of Sonarr, Radarr, Prowlarr or nzbhydra. Do not change it in NZBGet's Settings > Security: nginx would keep sending the old one (if done, run bash /etc/swizzin/scripts/nginx/nzbget.sh && systemctl reload nginx)"

    echo_progress_start "Enabling nzbget for all users"
    for u in "${users[@]}"; do
        [[ " ${failed[*]} " == *" $u "* ]] && continue
        systemctl enable -q nzbget@$u 2>&1 | tee -a $log
        systemctl start nzbget@$u
    done
    echo_progress_done
    [[ ${#failed[@]} -eq 0 ]]
}

function _cleanup() {
    rm -rf "$nzbget_dir"
}

mapfile -t users < <(_get_user_list)
master=$(_get_master_username)
tmp_exec

if [[ -n $1 ]]; then
    users=($1)
    _download
    _install
    rc=$?
    _cleanup
    exit $rc
fi

_download
_service
_install
_cleanup
echo_success "Nzbget installed"
touch /install/.nzbget.lock
