#!/bin/bash
# Bazarr installation
# Author: liara
# Copyright (C) 2019 Swizzin
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

_install() {

    user=$(_get_master_username)
    #shellcheck source=sources/functions/python
    . /etc/swizzin/sources/functions/python

    apt_install python3-pip python3-dev python3-venv
    python3_venv "${user}" bazarr

    if [[ $(_os_arch) == arm64 ]]; then
        apt_install libxml2-dev libxslt1-dev python3-libxml2 python3-lxml unrar-free ffmpeg
    fi

    echo_progress_start "Downloading bazarr source"
    archive=$(mktemp) || exit 1
    tmp_cleanup_add "$archive"
    tag=$(github_latest_version morpheus65535/bazarr) || {
        echo_error "Could not find the latest Bazarr release"
        exit 1
    }
    url="https://github.com/morpheus65535/bazarr/releases/download/${tag}/bazarr.zip"
    wget --timeout=30 --tries=3 "$url" -O "$archive" >> "$log" 2>&1 || {
        echo_error "Failed to download"
        exit 1
    }
    release_digest_ok "$archive" "$url" || {
        echo_error "The Bazarr download did not pass its sha256 check, see $log"
        exit 1
    }
    echo_progress_done "Souce downloaded"

    echo_progress_start "Extracting zip"
    # the data box remove kept moves aside, by a rename, then back into the new release
    kept_data=
    if [[ -d /opt/bazarr/data && ! -L /opt/bazarr/data ]]; then
        kept_data=$(mktemp -d /opt/bazarr-data.XXXXXX) || exit 1
        mv /opt/bazarr/data "$kept_data/" || exit 1
    fi
    rm -rf /opt/bazarr
    mkdir /opt/bazarr
    unzip "$archive" -d /opt/bazarr >> "$log" 2>&1 || {
        echo_error "Failed to extract zip"
        [[ -n $kept_data ]] && echo_info "The kept data of Bazarr is in ${kept_data}/data"
        exit 1
    }
    if [[ -n $kept_data ]]; then
        mv "$kept_data/data" /opt/bazarr/data && rmdir "$kept_data"
    fi
    echo_progress_done "Zip extracted"

    # the kept data is already the master's, who could have put links in it: root never walks it
    skip=()
    [[ -n $kept_data ]] && skip=(-path /opt/bazarr/data -prune -o)
    find /opt/bazarr -mindepth 1 "${skip[@]}" -exec chown -h "${user}": {} +
    chown "${user}": /opt/bazarr

    echo_progress_start "Installing python dependencies"
    # shellcheck disable=SC2024 # root writes its own log: the app account must not
    sudo -u "${user}" bash -c "/opt/.venv/bazarr/bin/pip3 install -r /opt/bazarr/requirements.txt" >> "$log" 2>&1 || {
        echo_error "Dependencies failed to install"
        exit 1
    }
    # the Sonarr and Radarr API keys and the login go in config, the notification addresses and their tokens in db, and
    # Bazarr writes with umask 0002: the master's only, before the first file is written
    if ! _as_user "$user" mkdir -p /opt/bazarr/data/config/ || ! _as_user "$user" chmod 700 /opt/bazarr/data /opt/bazarr/data/config; then
        echo_error "Could not create /opt/bazarr/data/config as ${user}"
        exit 1
    fi
    echo_progress_done "Dependencies installed"
}

# _arr_section <app> <section>: appends that section of Bazarr's config.ini (sonarr or radarr), with the app's local
# port, URL base and API key read as the master (servarr_api). Fails with a warning when they cannot be read
_arr_section() {
    local api url port base
    if ! api=$(servarr_api "$1"); then
        echo_warn "${1^} configuration was not found, configure api key, port and url base manually in bazarr"
        return 1
    fi
    url=${api% *}
    url=${url#http://127.0.0.1:}
    port=${url%%/*}
    base=${url#"$port"}
    _as_user "$user" tee -a /opt/bazarr/data/config/config.ini > /dev/null << ARRC

[$2]
apikey = ${api#* }
full_update = Daily
ip = 127.0.0.1
only_monitored = False
base_url = ${base:-/}
ssl = False
port = ${port}
ARRC
}

_config() {
    #shellcheck source=sources/functions/bazarr
    . /etc/swizzin/sources/functions/bazarr
    # a config.yaml box remove kept: its settings stay, the master's login gets their current password
    if _as_user "$user" test -f "$bazarr_config"; then
        echo_info "Bazarr uses its kept settings again"
        password=$(_get_user_password "$user")
        if [[ -z $password ]]; then
            echo "Bazarr: no password found for ${user}" >> "$log"
            bazarr_has_login || install_no_login bazarr Bazarr bazarr
            echo_warn "No password found for ${user}: Bazarr keeps the login it already has"
        elif ! bazarr_set_login "$user" "$password" own; then
            bazarr_has_login || install_no_login bazarr Bazarr bazarr
            echo_warn "Bazarr's login is not the master's, left as it is (see $log)"
        fi
        unset password
        return
    fi
    # one left by an install stopped before Bazarr's first start: the sections below are appended
    _as_user "$user" rm -f /opt/bazarr/data/config/config.ini
    #shellcheck source=sources/functions/servarr
    . /etc/swizzin/sources/functions/servarr
    sonarr_config=false
    radarr_config=false
    if [[ -f /install/.sonarr.lock ]]; then
        echo_progress_start "Configuring bazarr to work with sonarr"
        _arr_section sonarr sonarr && sonarr_config=true
        echo_progress_done
    fi

    if [[ -f /install/.radarr.lock ]]; then
        echo_progress_start "Configuring bazarr to work with radarr"
        _arr_section radarr radarr && radarr_config=true
        echo_progress_done
    fi

    # its own login too, the one nginx passes on: other local accounts reach its port without going through nginx
    password=$(_get_user_password "$user")
    if [[ -n $password ]]; then
        # quoted: Bazarr reads each value as a Python literal when it turns the ini into its config.yaml
        _as_user "$user" tee -a /opt/bazarr/data/config/config.ini > /dev/null << BAZA
[auth]
type = 'basic'
username = '${user}'
password = '$(_bazarr_md5 "$password")'

BAZA
    else
        echo "Bazarr: no password found for ${user}" >> "$log"
        install_no_login bazarr Bazarr bazarr
    fi
    unset password

    # no Google Analytics events (each subtitle download, versions)
    _as_user "$user" tee -a /opt/bazarr/data/config/config.ini > /dev/null << BAZN
[analytics]
enabled = False

BAZN

    _as_user "$user" tee -a /opt/bazarr/data/config/config.ini > /dev/null << BAZC
[general]
ip = 0.0.0.0
base_url = /
BAZC

    if [[ -f /install/.sonarr.lock ]] && [[ "${sonarr_config}" == "true" ]]; then
        echo "use_sonarr = True" | _as_user "$user" tee -a /opt/bazarr/data/config/config.ini > /dev/null
    else
        echo "use_sonarr = False" | _as_user "$user" tee -a /opt/bazarr/data/config/config.ini > /dev/null
    fi

    if [[ -f /install/.radarr.lock ]] && [[ "${radarr_config}" == "true" ]]; then
        echo "use_radarr = True" | _as_user "$user" tee -a /opt/bazarr/data/config/config.ini > /dev/null
    else
        echo "use_radarr = False" | _as_user "$user" tee -a /opt/bazarr/data/config/config.ini > /dev/null

    fi
}

_nginx() {

    if [[ -f /install/.nginx.lock ]]; then
        echo_progress_start "Configuring nginx"
        bash /etc/swizzin/scripts/nginx/bazarr.sh || exit 1
        systemctl reload nginx
        echo_progress_done "nginx configured"
        echo_warn "If the bazarr wizard comes up, ensure that baseurl is set to: /bazarr/"
    else
        echo_warn_open Bazarr "http://<your server>:6767"
    fi
}

_systemd() {
    echo_progress_start "Creating and starting service"
    cat > /etc/systemd/system/bazarr.service << BAZ
[Unit]
Description=Bazarr for ${user}
After=syslog.target network.target

[Service]
WorkingDirectory=/opt/bazarr
User=${user}
Group=${user}
NoNewPrivileges=yes
$(unit_hide_keys "$user")
UMask=0002
Restart=on-failure
RestartSec=5
# Bazarr exits -100 (EXIT_INTERRUPT) when stopped
SuccessExitStatus=156
Type=simple
ExecStart=/opt/.venv/bazarr/bin/python3 /opt/bazarr/bazarr.py
KillSignal=SIGINT
TimeoutStopSec=20
SyslogIdentifier=bazarr.${user}

[Install]
WantedBy=multi-user.target
BAZ

    systemctl enable -q --now bazarr 2>&1 | tee -a "$log"
    echo_progress_done "Service started"
}

_install
_config
_nginx
_systemd
# any answer: its first start turns config.ini into config.yaml
if ! wait_http http://127.0.0.1:6767/ 300; then
    echo_error "Bazarr did not start (journalctl -u bazarr)"
    exit 1
fi

touch /install/.bazarr.lock

echo_success "Bazarr installed"
