#!/bin/bash
# Kavita installer

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/kavita
. /etc/swizzin/sources/functions/kavita

user=$(_get_master_username)
port=$(port 10001 32001)

kavita_download_latest

echo_progress_start "Configuring Kavita"
# the token key signs the logins: one per server, kept off the command lines.
# On 127.0.0.1 until the master is its admin.
# The config folder is the master's (kavita_download_latest): written as them, mode 600
# shellcheck disable=SC2016 # the $ is jq's
if SWIZ_PORT=$port _rewrite_file "$user" "$kavita_settings" jq '.Port = ($ENV.SWIZ_PORT | tonumber) | .IpAddresses = "127.0.0.1" | .BaseUrl = "/"' 2>> "$log"; then
    echo_info "Kavita uses its kept settings again"
elif ! _keep_user_copy "$user" "$kavita_settings" || ! openssl rand -hex 64 | jq -R --argjson port "$port" \
    '{TokenKey: ., Port: $port, IpAddresses: "127.0.0.1", BaseUrl: "/", Cache: 75}' |
    _write_user_file "$user" "$kavita_settings"; then
    echo_error "Could not write $kavita_settings"
    exit 1
fi

cat > /etc/systemd/system/kavita.service <<- SERV
	[Unit]
	Description=Kavita, library for books, comics and manga
	After=network.target

	[Service]
	User=${user}
	Group=${user}
	NoNewPrivileges=yes
	$(unit_hide_keys "$user")
	WorkingDirectory=${kavita_dir}
	ExecStart=${kavita_dir}/Kavita
	TimeoutStopSec=20
	Restart=on-failure

	[Install]
	WantedBy=multi-user.target
SERV
systemctl daemon-reload
echo_progress_done

if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Configuring nginx for Kavita"
    bash /etc/swizzin/scripts/nginx/kavita.sh || exit 1
    systemctl reload nginx
    echo_progress_done
fi

# until the master is its admin, no other local account reaches it either
firststart_guard kavita "$port"
systemctl enable -q --now kavita >> "$log" 2>&1
if ! _kavita_answers; then
    echo_error "Kavita did not start (journalctl -u kavita)"
    exit 1
fi
kavita_create_admin
admin=$?
((admin == 2)) && install_no_login kavita Kavita kavita
touch /install/.kavita.lock
# no account: closed, and why is said above
((admin == 0)) || exit 0

if [[ -f /install/.nginx.lock ]]; then
    echo_success "Kavita installed, on /kavita/"
else
    echo_success "Kavita installed, on port ${port}"
    echo_warn_open Kavita "http://<your server>:${port}"
fi
echo_info "Add your libraries in Kavita's settings: folders under /home/${user} work"
