#!/bin/bash
# Flood for rtorrent installation script for swizzin
# Author: liara

_install() {
    #shellcheck source=sources/functions/npm
    . /etc/swizzin/sources/functions/npm
    npm_install

    echo_progress_start "Installing flood"
    npm install --global flood >> "${log}" 2>&1 || {
        echo_error "Flood failed to install, see ${log}"
        exit 1
    }
    echo_progress_done "Flood installed"
}

_systemd() {
    cat > "$flood_unit" << EOF
[Unit]
Description=Flood Web UI
After=network.target

[Service]
EnvironmentFile=/home/%i/.config/flood/env
ExecStart=/usr/bin/env flood -p \${FLOOD_PORT} -d /home/%i/.config/flood --allowedpath=/home/%i
User=%i
Restart=on-failure
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF
}

_nginx() {
    if [[ -f /install/.nginx.lock ]]; then
        echo_progress_start "Configuring nginx"
        bash /etc/swizzin/scripts/nginx/flood.sh
        systemctl reload nginx
        echo_progress_done "nginx configured"
    else
        flood_listen_no_nginx "$1"
    fi
}

_flood_port() {
    flood_port=$(port 3300 3400)
    _as_user "${user}" mkdir -p /home/${user}/.config/flood &&
        echo "FLOOD_PORT=${flood_port}" | _as_user "${user}" tee /home/${user}/.config/flood/env > /dev/null || {
        echo_warn "Could not write Flood's port for ${user}: Flood is not started for ${user}"
        return 1
    }
}

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/flood
. /etc/swizzin/sources/functions/flood

if [[ -n $1 ]]; then
    user=$1
    echo_progress_start "Assigning flood port to $user"
    _flood_port || exit 1
    flood_register "$user" || {
        echo_warn "Could not make the Flood account of ${user} (see $log)"
        exit 1
    }
    _nginx "$user"
    echo_progress_done "Done"
    exit 0
fi

_install
_systemd

readarray -t users < <(_get_user_list)
for user in "${users[@]}"; do
    echo_progress_start "Assigning flood port to $user and starting service"
    if _flood_port && systemctl enable --now flood@${user} >> ${log} 2>&1; then
        if ! flood_register "$user"; then
            systemctl disable -q flood@"${user}"
            echo_warn "Could not make the Flood account of ${user} (see $log): Flood of ${user} is stopped and disabled, to retry: bash /usr/local/bin/swizzin/install/flood.sh ${user} && systemctl enable --now flood@${user}"
        fi
    fi
    echo_progress_done "Done"
done

_nginx

echo_success "Flood installed"
touch /install/.flood.lock
