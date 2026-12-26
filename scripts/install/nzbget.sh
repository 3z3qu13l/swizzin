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
    local u=$master conf=/home/$master/nzbget/nzbget.conf kept_conf='' p rc port
    echo_progress_start "Installing nzbget for $u"
    # a nzbget.conf box remove kept goes back in place after the installer, with its servers, categories and login
    if (cd / && runuser -u "$u" -- test -f "$conf"); then
        kept_conf=1
        (cd / && runuser -u "$u" -- cp -p "$conf" "${conf}.swizzin-kept") || return 1
    fi
    if ! (cd / && runuser -u "$u" -- sh "$nzbget_installer" --destdir "/home/$u/nzbget") >> "$log" 2>&1; then
        echo_error "The nzbget installer failed for $u, see $log"
        return 1
    fi
    if [[ -n $kept_conf ]] && ! (cd / && runuser -u "$u" -- mv -f "${conf}.swizzin-kept" "$conf"); then
        echo_error "Could not put the kept ${conf} back: it is in ${conf}.swizzin-kept"
        return 1
    fi
    . /etc/swizzin/sources/functions/ssl
    create_self_ssl "$u"
    port=$(port_again "$(_user_conf_port "$u" "$conf" ControlPort)" 10001 32001 "$u") || return 1
    # only empty values: a kept conf already has its own. AuthorizedIP always empty: NZBGet's default 127.0.0.1, kept
    # or not, lets every local account in without the login
    (cd / && runuser -u "$u" -- sed -i -e "s/^SecureControl=no$/SecureControl=yes/" -e "s/^AuthorizedIP=.*/AuthorizedIP=/" -e "s/^ControlPort=.*/ControlPort=${port}/" -e "s|^SecureCert=$|SecureCert=/home/$u/.ssl/$u-self-signed.crt|" -e "s|^SecureKey=$|SecureKey=/home/$u/.ssl/$u-self-signed.key|" "$conf")
    # the home private first: nzbget.conf keeps the password in clear
    _home_private "$u" >> "$log" 2>&1
    # NZBGet's published default login (nzbget/tegbzn6789) would let anyone in; a kept random one stays, so the
    # download clients that use it keep working
    p=$(nzbget_password "$u") && [[ -n $kept_conf && $p != tegbzn6789 ]]
    rc=$?
    unset p
    if ((rc != 0)) && ! nzbget_new_login "$u"; then
        echo_error "NZBGet is not started: its login could not be set (see $log)"
        return 1
    fi
    echo_progress_done "Nzbget installed for $u"

    if [[ -f /install/.nginx.lock ]]; then
        echo_progress_start "Configuring nginx"
        bash /etc/swizzin/scripts/nginx/nzbget.sh || return 1
        systemctl reload nginx
        echo_progress_done
    else
        echo_warn_open NZBGet "http://<your server>:${port}"
    fi
    echo_info "NZBGet's login is ${master} and a random password, ControlPassword in ~/nzbget/nzbget.conf (readable by ${master} and root only): enter both in the NZBGet download client of Sonarr, Radarr, Prowlarr or nzbhydra. Do not change it in NZBGet's Settings > Security: nginx would keep sending the old one (if done, run . /etc/swizzin/sources/globals.sh; bash /etc/swizzin/scripts/nginx/nzbget.sh && nginx -t && systemctl reload nginx)"

    echo_progress_start "Enabling nzbget"
    systemctl enable -q "nzbget@$u" 2>&1 | tee -a "$log"
    systemctl start "nzbget@$u"
    if ! wait_http "http://127.0.0.1:${port}/" 300; then
        echo_error "NZBGet did not start (journalctl -u nzbget@${u})"
        return 1
    fi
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
