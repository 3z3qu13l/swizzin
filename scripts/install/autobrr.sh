#!/bin/bash
# autobrr installer
# ludviglundgren 2021 for Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/autobrr
. /etc/swizzin/sources/functions/autobrr
#shellcheck source=sources/functions/localguard
. /etc/swizzin/sources/functions/localguard

_systemd() {
    echo_progress_start "Installing Systemd service"
    cat > /etc/systemd/system/autobrr@.service << EOF
[Unit]
Description=autobrr service for %i
After=syslog.target network.target

[Service]
Type=exec
User=%i
Group=%i
NoNewPrivileges=yes
$(unit_hide_keys %i)
ExecStart=/usr/bin/autobrr --config=/home/%i/.config/autobrr/
Restart=on-failure
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF
    echo_progress_done "Service installed"
}

_nginx() {
    if [[ -f /install/.nginx.lock ]]; then
        echo_progress_start "Configuring nginx for autobrr"
        bash /etc/swizzin/scripts/nginx/autobrr.sh || exit 1
        systemctl reload nginx >> "$log" 2>&1
        echo_progress_done "Nginx configured for autobrr"
    fi
}

# This method will perform all logic related to user accounts. For each user when installed, and for only one user when via box adduser
_add_users() {
    started=()
    for user in "${users[@]}"; do
        echo_progress_start "Enabling autobrr for $user"
        if [[ -z $(_get_user_password "$user") ]]; then
            echo_warn "No password found for $user: autobrr is not set up for $user"
            echo_progress_done
            skipped=1
            continue
        fi

        # a config kept by box remove, with its database and the account in it, is used again as it is
        if _as_user "$user" test -f "/home/$user/.config/autobrr/config.toml"; then
            echo_info "autobrr of $user uses its kept settings and database again"
            if ! kept_port "$user" port 10000 12000; then
                echo_progress_done
                skipped=1
                continue
            fi
            _get_user_password "$user" | _as_user "$user" /usr/bin/autobrrctl --config "/home/$user/.config/autobrr" change-password "$user" >> "$log" 2>&1 ||
                # an install that stopped before the account: whoever opened it first would be its admin
                _get_user_password "$user" | _as_user "$user" /usr/bin/autobrrctl --config "/home/$user/.config/autobrr" create-user "$user" >> "$log" 2>&1 ||
                echo_warn "Could not give autobrr of $user its current password (see $log)"
            if ! _app_has_account autobrr "$user"; then
                systemctl disable -q --now "autobrr@$user" >> "$log" 2>&1
                echo_warn "autobrr of $user has no account and is not started (see $log)"
                echo_progress_done
                skipped=1
                continue
            fi
        else
            # get random available port
            port=$(port 10000 12000)

            # generate a sessionSecret
            sessionSecret="$(head /dev/urandom | tr -dc A-Za-z0-9 | head -c16)"

            # its default (legacy) base URL mode only works behind a proxy that strips /autobrr/: the root on its own port
            base_url=/
            host=0.0.0.0
            # behind nginx from its first start: nginx/autobrr.sh only moves an autobrr installed before nginx
            if [[ -f /install/.nginx.lock ]]; then
                base_url=/autobrr/
                host=127.0.0.1
            fi

            _as_user "$user" mkdir -p "/home/$user/.config/autobrr/"

            _as_user "$user" tee "/home/$user/.config/autobrr/config.toml" > /dev/null << CFG
# config.toml
# Hostname / IP
#
# Default: "localhost"
#
host = "${host}"
# Port
#
# Default: 8989
#
port = ${port}
# Base url
# Set custom baseUrl eg /autobrr/ to serve in subdirectory.
# Not needed for subdomain, or by accessing with the :port directly.
#
# Optional
#
baseUrl = "${base_url}"
# autobrr logs file
# If not defined, logs to stdout
#
# Optional
#
logPath = "/home/${user}/.config/autobrr/logs/autobrr.log"
# Log level
#
# Default: "DEBUG"
#
# Options: "ERROR", "DEBUG", "INFO", "WARN"
#
logLevel = "DEBUG"

# Session secret
#
sessionSecret = "${sessionSecret}"
CFG

            _get_user_password "$user" | _as_user "$user" /usr/bin/autobrrctl --config "/home/$user/.config/autobrr" create-user "$user" >> "$log" 2>&1 || {
                echo_error "Failed to execute autobrrctl command (see $log)"
                exit 1
            }
        fi

        # before its first start: only its owner, nginx and root reach its port
        local_guard_update autobrr
        systemctl enable -q --now autobrr@"${user}" 2>&1 | tee -a "$log"
        started+=("$user")
        echo_progress_done "Started autobrr for $user"
        [[ -f /install/.nginx.lock ]] || echo_warn_open "autobrr of $user" "http://<your server>:${port}"

    done
    [[ -z $skipped ]]
}

##############################

# If `box adduser` is running, only do _add_users and then exit. Otherwise, run the whole installer
if [ -n "$1" ]; then
    users=("$1")
    _add_users || exit 1
    _nginx
    user_app_answers autobrr "$1" || {
        echo_error "autobrr did not start for $1 (journalctl -u autobrr@$1)"
        systemctl disable -q --now "autobrr@$1" >> "$log" 2>&1
        exit 1
    }
    exit 0
fi

autobrr_download_latest
_systemd

readarray -t users < <(_get_user_list)
_add_users
_nginx
peruser_answers autobrr "${started[@]}" || exit 1

touch "/install/.autobrr.lock"
echo_success "autobrr installed"
