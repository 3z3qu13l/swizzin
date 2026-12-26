#!/bin/bash
# Flood for rtorrent installation script for swizzin
# Author: liara

_systemd() {
    cat > "$flood_unit" << EOF
[Unit]
Description=Flood Web UI
After=network.target

[Service]
ExecStart=/usr/bin/node ${flood_js} -p \${FLOOD_PORT} -d /home/%i/.config/flood --allowedpath=/home/%i
User=%i
$(unit_sandbox full)
$(unit_hide_keys %i)
Restart=on-failure
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF
}

_nginx() {
    if [[ -f /install/.nginx.lock ]]; then
        echo_progress_start "Configuring nginx"
        bash /etc/swizzin/scripts/nginx/flood.sh || exit 1
        systemctl reload nginx
        echo_progress_done "nginx configured"
    else
        flood_listen_no_nginx "$1"
    fi
}

# _flood_port: gives $user's Flood its port, the one it has when it is set up already (a rerun: nginx's upstream and the
# owner-only rule name it) and that port is still free
_flood_port() {
    flood_port=$(port_again "$(flood_port "$user")" 3300 3400 "$user")
    { _as_user "${user}" mkdir -p "/home/${user}/.config/flood" &&
        flood_set_port "$user" "$flood_port"; } || {
        echo_warn "Could not write Flood's port for ${user}: Flood is not started for ${user}"
        return 1
    }
}

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/flood
. /etc/swizzin/sources/functions/flood
#shellcheck source=sources/functions/localguard
. /etc/swizzin/sources/functions/localguard

if [[ -n $1 ]]; then
    user=$1
    echo_progress_start "Assigning flood port to $user"
    _flood_port || exit 1
    # before its first start: no other local account makes its account first
    local_guard_update
    flood_register "$user" || {
        # not started again at boot, with an account that is not theirs
        systemctl disable -q flood@"${user}"
        echo_warn "Could not set up the Flood account of ${user} (see $log): Flood of ${user} is stopped and disabled"
        exit 1
    }
    _nginx "$user"
    echo_progress_done "Done"
    exit 0
fi

flood_download_latest
_systemd

readarray -t users < <(_get_user_list)
ported=()
for user in "${users[@]}"; do
    _flood_port && ported+=("$user")
done
# before their first start: no other local account makes a user's account first
local_guard_update flood
down=()
for user in "${ported[@]}"; do
    echo_progress_start "Starting Flood for $user"
    if ! systemctl enable --now "flood@${user}" >> "${log}" 2>&1 || ! flood_register "$user"; then
        down+=("$user")
        systemctl disable -q --now flood@"${user}"
        echo_warn "Could not set up the Flood account of ${user} (see $log): Flood of ${user} is stopped and disabled, to retry, in a root shell: . /etc/swizzin/sources/globals.sh && bash /usr/local/bin/swizzin/install/flood.sh ${user} && systemctl enable --now flood@${user}"
    fi
    echo_progress_done "Done"
done
peruser_down flood "${ported[*]}" "${down[@]}" || exit 1

_nginx

echo_success "Flood installed"
touch /install/.flood.lock
