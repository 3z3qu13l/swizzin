#!/bin/bash
# shellcheck disable=SC1091
# Author: Flying_sausages 2020 for Swizzin

############################################################
# Functions
############################################################

_mkservice_transmission() {
    echo_progress_start "Creating systemd services"
    cat > /etc/systemd/system/transmission@.service << EOF
[Unit]
Description=Transmission BitTorrent Daemon for %i
After=network.target

[Service]
User=%i
Group=%i
$(unit_sandbox full)
$(unit_hide_keys %i)
Type=simple
ExecStart=/usr/bin/transmission-daemon -f --log-error --logfile /home/%i/.config/transmission-daemon/transmission.log
ExecReload=/bin/kill -s HUP \$MAINPID
Restart=on-failure
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF
    systemctl daemon-reload
    echo_progress_done "Done"
}

_start_transmission() {
    #This always needs to be done only after the configs have been made, otherwise transmission will overwrite them.
    echo_progress_start "Starting transmission instance for $user"
    # shellcheck disable=SC2154 # log is exported by globals.sh
    systemctl enable -q "transmission@${user}" 2>> "$log"
    service "transmission@${user}" start
    echo_progress_done "Instance started"
}

_setenv_transmission() {
    echo_log_only "Setting environment variables"
    [[ -z $download_dir ]] && export download_dir='transmission/downloads'
    echo_log_only "download_dir = $download_dir"

    [[ -z $incomplete_dir ]] && export incomplete_dir='transmission/incomplete'
    echo_log_only "incomplete_dir = $incomplete_dir"

    [[ -z $incomplete_dir_enabled ]] && export incomplete_dir_enabled="false"
    echo_log_only "incomplete_dir_enabled = $incomplete_dir_enabled"

    # behind nginx, only nginx needs to reach it; without nginx this port is the only way in
    if [[ -f /install/.nginx.lock ]]; then rpc_bind_address=127.0.0.1; else rpc_bind_address=0.0.0.0; fi
    echo_log_only "rpc_bind_address = $rpc_bind_address"

    [[ -z $rpc_whitelist ]] && export rpc_whitelist='*.*.*.*'
    echo_log_only "rpc_whitelist = $rpc_whitelist"

    [[ -z $rpc_whitelist_enabled ]] && export rpc_whitelist_enabled='0'
    echo_log_only "rpc_whitelist_enabled = $rpc_whitelist_enabled"

    . /etc/swizzin/sources/functions/transmission
    . /etc/swizzin/sources/functions/utils
    # above Jackett's 9117
    [[ -z $rpc_port ]] && rpc_port=$(port 9118 9490)
    export rpc_port
    echo_log_only "rpc_port = $rpc_port"

    [[ -z $peer_port ]] && peer_port=$(transmission_peer_port)
    export peer_port
    echo_log_only "peer_port = $peer_port"

    [[ -z $rpc_password ]] && rpc_password=$(_get_user_password "${user}")
    export rpc_password

    [[ -z $watch_dir ]] && export watch_dir='transmission/watch'
    [[ -z $watch_dir_enabled ]] && export watch_dir_enabled="true"
}

_unsetenv_transmission() {
    unset rpc_port
    unset peer_port
    unset rpc_password
}

_mkdir_transmission() {
    echo_progress_start "Creating directories for $user"
    _as_user "${user}" mkdir -p /home/"${user}"/"${download_dir}" /home/"${user}"/.config/transmission-daemon/{blocklists,resume,torrents} || {
        echo_warn "Could not create Transmission's folders for ${user}"
        return 1
    }

    if [[ $incomplete_dir_enabled = "true" ]]; then
        _as_user "${user}" mkdir -p "/home/${user}/${incomplete_dir}" || {
            echo_warn "Could not create Transmission's incomplete folder for ${user}"
            return 1
        }
    fi

    if [[ $watch_dir_enabled = "true" ]]; then
        _as_user "${user}" mkdir -p "/home/${user}/${watch_dir}" || {
            echo_warn "Could not create Transmission's watch folder for ${user}"
            return 1
        }
    fi
    # the folder nginx serves, whatever download_dir is
    _www_acl_served "${user}" transmission/downloads >> "$log" 2>&1 || echo_warn "Could not let nginx read /home/${user}/transmission/downloads"

    echo_progress_done "Directories created"
}

_mkconf_transmission() {
    if [[ -z $rpc_port || -z $peer_port ]]; then
        echo_warn "No free port left for the Transmission of ${user}"
        return 1
    fi
    if [[ -z $rpc_password ]]; then
        echo_warn "No password found for ${user}: Transmission would have no login"
        return 1
    fi
    echo_progress_start "Creating config for $user"
    # removed and written as the user: Transmission can read it under any umask, and a symlink placed there only reaches the user's own files
    runuser -u "${user}" -- rm -f "/home/${user}/.config/transmission-daemon/settings.json"
    _as_user "${user}" tee "/home/${user}/.config/transmission-daemon/settings.json" > /dev/null << EOF || {
{
    "alt-speed-down": 50,
    "alt-speed-enabled": false,
    "alt-speed-time-begin": 540,
    "alt-speed-time-day": 127,
    "alt-speed-time-enabled": false,
    "alt-speed-time-end": 1020,
    "alt-speed-up": 50,
    "bind-address-ipv4": "0.0.0.0",
    "bind-address-ipv6": "::",
    "blocklist-enabled": false,
    "blocklist-url": "http://www.example.com/blocklist",
    "cache-size-mb": 4,
    "dht-enabled": false,
    "download-dir": "/home/${user}/${download_dir}",
    "download-limit": 100,
    "download-limit-enabled": 0,
    "download-queue-enabled": true,
    "download-queue-size": 5,
    "encryption": 1,
    "idle-seeding-limit": 30,
    "idle-seeding-limit-enabled": false,
    "incomplete-dir": "/home/${user}/${incomplete_dir}",
    "incomplete-dir-enabled": ${incomplete_dir_enabled},
    "lpd-enabled": false,
    "max-peers-global": 200,
    "message-level": 1,
    "peer-congestion-algorithm": "",
    "peer-id-ttl-hours": 6,
    "peer-limit-global": 200,
    "peer-limit-per-torrent": 50,
    "peer-port": ${peer_port},
    "peer-port-random-high": 65535,
    "peer-port-random-low": 49152,
    "peer-port-random-on-start": false,
    "peer-socket-tos": "default",
    "pex-enabled": true,
    "port-forwarding-enabled": false,
    "preallocation": 1,
    "prefetch-enabled": true,
    "queue-stalled-enabled": true,
    "queue-stalled-minutes": 30,
    "ratio-limit": 2,
    "ratio-limit-enabled": false,
    "rename-partial-files": true,
    "rpc-authentication-required": true,
    "rpc-bind-address": "${rpc_bind_address}",
    "rpc-enabled": true,
    "rpc-host-whitelist": "",
    "rpc-host-whitelist-enabled": true,
    "rpc-password": $(printf %s "$rpc_password" | jq -Rs .),
    "rpc-port": ${rpc_port},
    "rpc-url": "/transmission/",
    "rpc-username": "${user}",
    "rpc-whitelist": "${rpc_whitelist}",
    "rpc-whitelist-enabled": ${rpc_whitelist_enabled},
    "scrape-paused-torrents-enabled": true,
    "script-torrent-done-enabled": false,
    "script-torrent-done-filename": "",
    "seed-queue-enabled": false,
    "seed-queue-size": 10,
    "speed-limit-down": 100,
    "speed-limit-down-enabled": false,
    "speed-limit-up": 100,
    "speed-limit-up-enabled": false,
    "start-added-torrents": true,
    "trash-original-torrent-files": false,
    "umask": 18,
    "upload-limit": 100,
    "upload-limit-enabled": 0,
    "upload-slots-per-torrent": 14,
    "utp-enabled": true,
    "watch-dir": "/home/${user}/${watch_dir}",
    "watch-dir-enabled": ${watch_dir_enabled}
}
EOF
        echo_warn "Could not write Transmission's settings.json for ${user}"
        return 1
    }
    echo_progress_done "Config created"
    if [[ ! -f /install/.nginx.lock ]]; then
        echo_warn_open "Transmission of ${user}" "http://<your server>:${rpc_port}"
    fi
}

_nginx_transmission() {
    echo_progress_start "Creating nginx config"
    if [[ -f /install/.nginx.lock ]]; then
        bash /etc/swizzin/scripts/nginx/transmission.sh || exit 1
        systemctl reload nginx
    fi
}

##########################################################################
# Script Main
##########################################################################

export DEBIAN_FRONTEND=noninteractive

readarray -t users < <(_get_user_list)

#shellcheck source=sources/functions/localguard
. /etc/swizzin/sources/functions/localguard

# Extra-user-only functions
if [[ -n $1 ]]; then
    user=$1
    echo_info "Configuring transmission for $user"
    _setenv_transmission
    # a daemon started without its settings.json listens on its defaults, with no login
    _mkdir_transmission || exit 1
    _mkconf_transmission || exit 1
    _apparmor_transmission "/home/${user}/${download_dir}" "/home/${user}/${incomplete_dir}" "/home/${user}/${watch_dir}"
    _nginx_transmission
    _unsetenv_transmission
    # only its owner, nginx and root reach its port from its first start
    local_guard_update
    _start_transmission
    exit 0
fi

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
. /etc/swizzin/sources/functions/transmission
_install_transmission
_mkservice_transmission
failed=()
for user in "${users[@]}"; do
    echo_progress_start "Setting up transmission for $user"
    _setenv_transmission
    if ! _mkdir_transmission || ! _mkconf_transmission; then
        failed+=("$user")
        _unsetenv_transmission
        echo_warn "Transmission is not set up for $user and is not started"
        continue
    fi
    _apparmor_transmission "/home/${user}/${download_dir}" "/home/${user}/${incomplete_dir}" "/home/${user}/${watch_dir}"
    _unsetenv_transmission
    echo_progress_done "Transmission set up for $user"
done

if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Creating nginx config"
    _nginx_transmission
    echo_progress_done "Nginx configured"
fi

# before their first start: only its owner, nginx and root reach each user's port
local_guard_update transmission
for user in "${users[@]}"; do
    [[ " ${failed[*]} " == *" $user "* ]] && continue
    _start_transmission
done

# the master's instance, unless its setup failed above
master=$(_get_master_username)
if [[ " ${failed[*]} " != *" $master "* ]] &&
    ! wait_http "http://127.0.0.1:$(runuser -u "$master" -- jq -r '.["rpc-port"]' "/home/${master}/.config/transmission-daemon/settings.json")/transmission/rpc" 300; then
    echo_error "Transmission did not start (journalctl -u transmission@${master})"
    exit 1
fi
echo_success "Transmission installed"

touch /install/.transmission.lock
