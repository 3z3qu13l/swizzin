#!/bin/bash
# netronome installer
# soup 2025 for Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/netronome
. /etc/swizzin/sources/functions/netronome

_systemd() {
    echo_progress_start "Installing Systemd service"
    cat > /etc/systemd/system/netronome@.service << EOF
[Unit]
Description=netronome service for %i
After=syslog.target network.target

[Service]
Type=exec
User=%i
Group=%i
NoNewPrivileges=yes
$(unit_hide_keys %i)
ExecStart=/usr/bin/netronome --config=/home/%i/.config/netronome/config.toml serve
AmbientCapabilities=CAP_NET_RAW
CapabilityBoundingSet=CAP_NET_RAW
Restart=on-failure
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF
    echo_progress_done "Service installed"
}

_nginx() {
    if [[ -f /install/.nginx.lock ]]; then
        echo_progress_start "Configuring nginx for netronome"
        bash /etc/swizzin/scripts/nginx/netronome.sh || exit 1
        systemctl reload nginx >> "$log" 2>&1
        echo_progress_done "Nginx configured for netronome"
    fi
}

# _add_master: writes the master's config and login, then starts their netronome
_add_master() {
    echo_progress_start "Enabling netronome for $user"
    if [[ -z $(_get_user_password "$user") ]]; then
        echo_error "No password found for $user: netronome would have no login"
        exit 1
    fi

    # a config kept by box remove, with its database and the account in it, is used again as it is
    if _as_user "$user" test -f "/home/$user/.config/netronome/config.toml"; then
        echo_info "netronome of $user uses its kept settings and database again"
        kept_port "$user" port 10000 10200 server || exit 1
        _get_user_password "$user" | _as_user "$user" /usr/bin/netronome --config "/home/$user/.config/netronome/config.toml" change-password "$user" >> "$log" 2>&1 ||
            # an install that stopped before the account: whoever opened it first would be its admin
            _get_user_password "$user" | _as_user "$user" /usr/bin/netronome --config "/home/$user/.config/netronome/config.toml" create-user "$user" >> "$log" 2>&1 ||
            echo_warn "Could not give netronome its current password (see $log)"
        if ! _app_has_account netronome "$user"; then
            systemctl disable -q --now "netronome@$user" >> "$log" 2>&1
            echo_error "netronome has no account and is not started (see $log)"
            exit 1
        fi
    else
        # get random available port
        port=$(port 10000 10200)

        # generate a sessionSecret
        sessionSecret="$(head /dev/urandom | tr -dc A-Za-z0-9 | head -c32)"

        # behind nginx from its first start: nginx/netronome.sh only moves a netronome installed before nginx
        host=0.0.0.0
        [[ -f /install/.nginx.lock ]] && host=127.0.0.1

        _as_user "$user" mkdir -p "/home/$user/.config/netronome/"

        _as_user "$user" tee "/home/$user/.config/netronome/config.toml" > /dev/null << CFG
# Netronome Configuration

[database]
type = "sqlite"
path = "netronome.db"

[server]
host = "${host}"
port = ${port}
base_url = "/netronome"

[logging]
level = "warn"  # trace, debug, info, warn, error, fatal, panic

[speedtest]
timeout = 30

[speedtest.iperf]
test_duration = 10
parallel_conns = 4

[session]
session_secret = "${sessionSecret}"
CFG

        _get_user_password "$user" | _as_user "$user" /usr/bin/netronome --config "/home/$user/.config/netronome/config.toml" create-user "$user" >> "$log" 2>&1 || {
            echo_error "Failed to execute netronome command"
            exit 1
        }
    fi

    systemctl enable -q --now netronome@"${user}" 2>&1 | tee -a "$log"
    echo_progress_done "Started netronome for $user"
    [[ -f /install/.nginx.lock ]] || echo_warn_open netronome "http://<your server>:${port}/netronome"
}

##############################

echo_progress_start "Installing dependencies"
apt_install iperf3
echo_progress_done "Dependencies installed"

netronome_download_latest
_systemd

user=$(_get_master_username)
_add_master
_nginx
peruser_answers netronome "$user" || exit 1

touch "/install/.netronome.lock"
echo_success "netronome installed"
