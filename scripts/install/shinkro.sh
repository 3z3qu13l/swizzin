#!/bin/bash
# shinkro installer
# 2025 for Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/shinkro
. /etc/swizzin/sources/functions/shinkro

_systemd() {
    echo_progress_start "Installing Systemd service"
    cat > /etc/systemd/system/shinkro@.service << EOF
[Unit]
Description=shinkro service for %i
Wants=network-online.target
After=syslog.target network-online.target

[Service]
Type=exec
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

# _add_master: writes the master's config and login, then starts their shinkro
_add_master() {
    echo_progress_start "Enabling shinkro for $user"
    # a config kept by box remove, with its database and the account in it, is used again as it is
    if _as_user "$user" test -f "/home/$user/.config/shinkro/config.toml"; then
        echo_info "shinkro of $user uses its kept settings and database again"
        port=$(_user_conf_port "$user" "/home/$user/.config/shinkro/config.toml" Port)
    else
        # get random available port
        port=$(port 10000 12000)

        # generate sessionSecret (32 character hex string)
        sessionSecret="$(head /dev/urandom | tr -dc A-Fa-f0-9 | head -c32)"

        # generate encryptionKey (64 character hex string)
        encryptionKey="$(head /dev/urandom | tr -dc A-Fa-f0-9 | head -c64)"

        # behind nginx from its first start: nginx/shinkro.sh only moves a shinkro installed before nginx
        host=0.0.0.0
        [[ -f /install/.nginx.lock ]] && host=127.0.0.1

        _as_user "$user" mkdir -p "/home/$user/.config/shinkro/"

        # Run shinkro setup to create config, DB, and admin user; the password on its command line is a throwaway one,
        # every local account can read it there
        _as_user "$user" /usr/bin/shinkro setup --config="/home/$user/.config/shinkro" --username="$user" --password="$(tr -dc A-Za-z0-9 < /dev/urandom | head -c 16)" >> "$log" 2>&1 || {
            echo_error "Failed to execute shinkro setup command"
            exit 1
        }

        # Update config with our custom values (port, secrets, etc.)
        _as_user "$user" tee "/home/$user/.config/shinkro/config.toml" > /dev/null << CFG
Host = "${host}"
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
    fi

    shinkro_set_password "$user" "$(_get_user_password "$user")" || {
        echo_error "Failed to set the shinkro password of $user (see $log)"
        exit 1
    }

    systemctl enable -q --now shinkro@"${user}" 2>&1 | tee -a "$log"
    echo_progress_done "Started shinkro for $user"
    [[ -f /install/.nginx.lock ]] || echo_warn_open shinkro "http://<your server>:${port}/shinkro/"
}

##############################

shinkro_download_latest
shinkro_deps
_systemd

user=$(_get_master_username)
_add_master
_nginx

touch "/install/.shinkro.lock"
echo_success "shinkro installed"
