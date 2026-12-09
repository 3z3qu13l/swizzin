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

_install() {

    user=$(cut -d: -f1 < /root/.master.info)
    #shellcheck source=sources/functions/pyenv
    . /etc/swizzin/sources/functions/pyenv

    apt_install python3-pip python3-dev python3-venv
    python3_venv ${user} bazarr

    if [[ $(_os_arch) == arm64 ]]; then
        apt_install libxml2-dev libxslt1-dev python3-libxml2 python3-lxml unrar-free ffmpeg
    fi

    echo_progress_start "Downloading bazarr source"
    wget https://github.com/morpheus65535/bazarr/releases/latest/download/bazarr.zip -O /tmp/bazarr.zip >> $log 2>&1 || {
        echo_error "Failed to download"
        exit 1
    }
    echo_progress_done "Souce downloaded"

    echo_progress_start "Extracting zip"
    rm -rf /opt/bazarr
    mkdir /opt/bazarr
    unzip /tmp/bazarr.zip -d /opt/bazarr >> $log 2>&1 || {
        echo_error "Failed to extract zip"
        exit 1
    }
    rm /tmp/bazarr.zip
    echo_progress_done "Zip extracted"

    chown -R "${user}": /opt/bazarr

    echo_progress_start "Installing python dependencies"
    sudo -u "${user}" bash -c "/opt/.venv/bazarr/bin/pip3 install -r /opt/bazarr/requirements.txt" >> $log 2>&1 || {
        echo_error "Dependencies failed to install"
        exit 1
    }
    _as_user "$user" mkdir -p /opt/bazarr/data/config/
    echo_progress_done "Dependencies installed"
}

_config() {
    if [[ -f /install/.sonarr.lock ]]; then
        echo_progress_start "Configuring bazarr to work with sonarr"

        # TODO: Use owner when the updaters are merged
        sonarrConfigFile=/home/${user}/.config/Sonarr/config.xml

        if [[ -f "${sonarrConfigFile}" ]]; then
            sonarrapi=$(grep -oP "ApiKey>\K[^<]+" "${sonarrConfigFile}")
            sonarrport=$(grep -oP "\<Port>\K[^<]+" "${sonarrConfigFile}")
            sonarrbase=$(grep -oP "UrlBase>\K[^<]+" "${sonarrConfigFile}")
            sonarr_config="true"
        else
            echo_warn "Sonarr configuration was not found in ${sonarrConfigFile}, configure api key, port and url base manually in bazarr"
            sonarr_config="false"
        fi

        _as_user "$user" tee -a /opt/bazarr/data/config/config.ini > /dev/null << SONC
[sonarr]
apikey = ${sonarrapi} 
full_update = Daily
ip = 127.0.0.1
only_monitored = False
base_url = /${sonarrbase}
ssl = False
port = ${sonarrport}
SONC

        echo_progress_done
    fi

    if [[ -f /install/.radarr.lock ]]; then
        echo_progress_start "Configuring bazarr to work with radarr"

        # TODO: Use owner when the updaters are merged
        radarrConfigFile=/home/${user}/.config/Radarr/config.xml

        if [[ -f "${radarrConfigFile}" ]]; then
            radarrapi=$(grep -oP "ApiKey>\K[^<]+" "${radarrConfigFile}")
            radarrport=$(grep -oP "\<Port>\K[^<]+" "${radarrConfigFile}")
            radarrbase=$(grep -oP "UrlBase>\K[^<]+" "${radarrConfigFile}")
            radarr_config="true"
        else
            echo_warn "Radarr configuration was not found in ${radarrConfigFile}, configure api key, port and url base manually in bazarr"
            radarr_config="false"
        fi

        _as_user "$user" tee -a /opt/bazarr/data/config/config.ini > /dev/null << RADC

[radarr]
apikey = ${radarrapi}
full_update = Daily
ip = 127.0.0.1
only_monitored = False
base_url = /${radarrbase}
ssl = False
port = ${radarrport}
RADC
        echo_progress_done
    fi

    # its own login too, the one nginx passes on: other local accounts reach its port without going through nginx
    #shellcheck source=sources/functions/bazarr
    . /etc/swizzin/sources/functions/bazarr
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
        echo_warn "No password found for ${user}: Bazarr has no login of its own, set one in its Settings > General"
    fi
    unset password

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
        bash /usr/local/bin/swizzin/nginx/bazarr.sh
        systemctl reload nginx
        echo_progress_done "nginx configured"
        echo_warn "If the bazarr wizard comes up, ensure that baseurl is set to: /bazarr/"
    else
        echo_info "Bazarr will run on port 6767"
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
UMask=0002
Restart=on-failure
RestartSec=5
Type=simple
ExecStart=/opt/.venv/bazarr/bin/python3 /opt/bazarr/bazarr.py
WorkingDirectory=/opt/bazarr
KillSignal=SIGINT
TimeoutStopSec=20
SyslogIdentifier=bazarr.${user}

[Install]
WantedBy=multi-user.target
BAZ

    chown -R ${user}: /opt/bazarr
    # the Sonarr and Radarr API keys are in there, and Bazarr writes with umask 0002: the master's only (as the owner)
    runuser -u "$user" -- chmod 700 /opt/bazarr/data/config

    systemctl enable -q --now bazarr 2>&1 | tee -a $log
    echo_progress_done "Service started"
}

_install
_config
_nginx
_systemd

touch /install/.bazarr.lock

echo_success "Bazarr installed"
