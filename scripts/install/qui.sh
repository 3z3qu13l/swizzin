#!/bin/bash
# qui installer
# soup 2025 for Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/qui
. /etc/swizzin/sources/functions/qui
#shellcheck source=sources/functions/localguard
. /etc/swizzin/sources/functions/localguard

_systemd() {
    echo_progress_start "Installing Systemd service"
    cat > /etc/systemd/system/qui@.service << EOF
[Unit]
Description=qui service for %i
After=syslog.target network.target

[Service]
Type=exec
User=%i
Group=%i
NoNewPrivileges=yes
$(unit_hide_keys %i)
ExecStart=/usr/bin/qui serve --config-dir=/home/%i/.config/qui/
Restart=on-failure
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF
    echo_progress_done "Service installed"
}

_nginx() {
    if [[ -f /install/.nginx.lock ]]; then
        echo_progress_start "Configuring nginx for qui"
        bash /etc/swizzin/scripts/nginx/qui.sh || exit 1
        systemctl reload nginx >> "$log" 2>&1
        echo_progress_done "Nginx configured for qui"
    fi
}

# This method will perform all logic related to user accounts. For each user when installed, and for only one user when via box adduser
_add_users() {
    started=()
    for user in "${users[@]}"; do
        password=$(_get_user_password "$user")
        # checked before anything is written: qui would start with no account
        if ! qui_password_ok "$password"; then
            echo_warn "qui cannot take an empty password, or one with a space, from a script: qui is not set up for $user. Give $user one without (box chpasswd $user), then run, in a root shell: . /etc/swizzin/sources/globals.sh && bash /usr/local/bin/swizzin/install/qui.sh $user"
            skipped=1
            continue
        fi
        echo_progress_start "Enabling qui for $user"

        # a config kept by box remove, with its database and the account in it, is used again as it is
        if _as_user "$user" test -f "/home/$user/.config/qui/config.toml"; then
            echo_info "qui of $user uses its kept settings and database again"
            if ! kept_port "$user" port 10300 10500; then
                echo_progress_done
                skipped=1
                continue
            fi
            printf '%s\n' "$password" | _as_user "$user" /usr/bin/qui change-password --config-dir "/home/$user/.config/qui/" --username "$user" >> "$log" 2>&1 ||
                # an install that stopped before the account: whoever opened it first would be its admin
                printf '%s\n' "$password" | _as_user "$user" /usr/bin/qui create-user --config-dir "/home/$user/.config/qui/" --username "$user" >> "$log" 2>&1 ||
                echo_warn "Could not give qui of $user its current password (see $log)"
            if ! _app_has_account qui "$user"; then
                systemctl disable -q --now "qui@$user" >> "$log" 2>&1
                echo_warn "qui of $user has no account and is not started (see $log)"
                echo_progress_done
                skipped=1
                continue
            fi
        else
            # get random available port
            port=$(port 10300 10500)

            # generate a sessionSecret
            sessionSecret="$(head /dev/urandom | tr -dc A-Za-z0-9 | head -c32)"

            # behind nginx from its first start: nginx/qui.sh only moves a qui installed before nginx
            host=0.0.0.0
            [[ -f /install/.nginx.lock ]] && host=127.0.0.1

            _as_user "$user" mkdir -p "/home/$user/.config/qui/"

            _as_user "$user" tee "/home/$user/.config/qui/config.toml" > /dev/null << CFG
# qui Configuration
host = "${host}"
port = ${port}
baseUrl = "/qui/"
level = "INFO"  # ERROR, DEBUG, INFO, WARN, TRACE
sessionSecret = "${sessionSecret}"
CFG
            # Create user account using qui CLI. The password goes through stdin, out of the process list
            printf '%s\n' "$password" | _as_user "$user" /usr/bin/qui create-user --config-dir "/home/$user/.config/qui/" --username "$user" >> "$log" 2>&1 || {
                echo_error "Failed to execute qui command"
                exit 1
            }
        fi

        # before its first start: only its owner, nginx and root reach its port
        local_guard_update qui
        systemctl enable -q --now qui@"${user}" 2>&1 | tee -a "$log"
        started+=("$user")
        echo_progress_done "Started qui for $user"
        [[ -f /install/.nginx.lock ]] || echo_warn_open "qui of $user" "http://<your server>:${port}/qui/"

    done
    [[ -z $skipped ]]
}

##############################

# If `box adduser` is running, only do _add_users and then exit. Otherwise, run the whole installer
if [ -n "$1" ]; then
    users=("$1")
    _add_users || exit 1
    _nginx
    user_app_answers qui "$1" || {
        echo_error "qui did not start for $1 (journalctl -u qui@$1)"
        systemctl disable -q --now "qui@$1" >> "$log" 2>&1
        exit 1
    }
    exit 0
fi

# No specific dependencies needed for qui

qui_download_latest
_systemd

readarray -t users < <(_get_user_list)
_add_users
_nginx
peruser_answers qui "${started[@]}" || exit 1

touch "/install/.qui.lock"
echo_success "qui installed"
