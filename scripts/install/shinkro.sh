#!/bin/bash
# shinkro installer
# 2025 for Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/shinkro
. /etc/swizzin/sources/functions/shinkro

_systemd() {
    type=simple
    if [[ $(systemctl --version | awk 'NR==1 {print $2}') -ge 240 ]]; then
        type="exec"
    fi

    echo_progress_start "Installing Systemd service"
    cat > /etc/systemd/system/shinkro@.service << EOF
[Unit]
Description=shinkro service for %i
Wants=network-online.target
After=syslog.target network-online.target

[Service]
Type=$type
User=%i
Group=%i
ExecStart=/usr/bin/shinkro --config=/home/%i/.config/shinkro/
Restart=on-failure
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF
    echo_progress_done "Service installed"
}

_nginx() {
    if [[ -f /install/.nginx.lock ]]; then
        echo_progress_start "Configuring nginx for shinkro"
        bash /etc/swizzin/scripts/nginx/shinkro.sh
        systemctl reload nginx >> "$log" 2>&1
        echo_progress_done "Nginx configured for shinkro"
    fi
}

# This method will perform all logic related to user accounts. For each user when installed, and for only one user when via box adduser
_add_users() {
    for user in "${users[@]}"; do
        echo_progress_start "Enabling shinkro for $user"

        # get random available port
        port=$(port 10000 12000)

        # generate sessionSecret (32 character hex string)
        sessionSecret="$(head /dev/urandom | tr -dc A-Fa-f0-9 | head -c32)"

        # generate encryptionKey (64 character hex string)
        encryptionKey="$(head /dev/urandom | tr -dc A-Fa-f0-9 | head -c64)"

        _as_user "$user" mkdir -p "/home/$user/.config/shinkro/"

        # Run shinkro setup to create config, DB, and admin user; the password on its command line is a throwaway one,
        # every local account can read it there
        _as_user "$user" /usr/bin/shinkro setup --config="/home/$user/.config/shinkro" --username="$user" --password="$(tr -dc A-Za-z0-9 < /dev/urandom | head -c 16)" >> "$log" 2>&1 || {
            echo_error "Failed to execute shinkro setup command"
            exit 1
        }

        # Update config with our custom values (port, secrets, etc.)
        _as_user "$user" tee "/home/$user/.config/shinkro/config.toml" > /dev/null << CFG
Host = "0.0.0.0"
Port = ${port}
BaseUrl = "/shinkro/"
SessionSecret = "${sessionSecret}"
EncryptionKey = "${encryptionKey}"
LogLevel = "INFO"
LogPath = "/home/${user}/.config/shinkro/logs/shinkro.log"
LogMaxSize = 50
LogMaxBackups = 3
CheckForUpdates = true
CFG

        shinkro_set_password "$user" "$(_get_user_password "$user")" || {
            echo_error "Failed to set the shinkro password of $user (see $log)"
            exit 1
        }

        systemctl enable -q --now shinkro@"${user}" 2>&1 | tee -a "$log"
        echo_progress_done "Started shinkro for $user"

    done
}

##############################

# If `box adduser` is running, only do _add_users and then exit. Otherwise, run the whole installer
if [ -n "$1" ]; then
    users=("$1")
    shinkro_deps
    _add_users
    _nginx
    exit 0
fi

shinkro_download_latest
shinkro_deps
_systemd

readarray -t users < <(_get_user_list)
_add_users
_nginx

touch "/install/.shinkro.lock"
echo_success "shinkro installed"
