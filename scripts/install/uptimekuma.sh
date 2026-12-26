#!/bin/bash
# Uptime Kuma installer: monitoring and alerting, on its own port (it cannot run under a sub-path)

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/uptimekuma
. /etc/swizzin/sources/functions/uptimekuma

user=$(_get_master_username)
datadir=$(_uptimekuma_datadir)
port=$(port 10001 32001)
# nginx serves it on its own HTTPS port, nginx/uptimekuma.sh
host=0.0.0.0
[[ -f /install/.nginx.lock ]] && host=127.0.0.1

uptimekuma_download_latest

echo_progress_start "Configuring Uptime Kuma"
runuser -u "$user" -- mkdir -p -m 700 "$datadir"
# the embedded SQLite database: no database choice on the first start. A kept file may name the admin's own MariaDB
_as_user "$user" test -s "$datadir/db-config.json" ||
    echo '{"type":"sqlite"}' | runuser -u "$user" -- tee "$datadir/db-config.json" > /dev/null

# the setup page would give the admin account to whoever opens it first
if ! uptimekuma_set_password "$user" "$(_get_user_password "$user")"; then
    echo_error "Could not create the Uptime Kuma account (see $log)"
    exit 1
fi

uptimekuma_open_ping

cat > "$uptimekuma_unit" <<- SERV
	[Unit]
	Description=Uptime Kuma, monitoring and alerting
	After=network-online.target
	Wants=network-online.target

	[Service]
	User=${user}
	Group=${user}
	WorkingDirectory=${uptimekuma_dir}
	Environment=NODE_ENV=production
	Environment=DATA_DIR=${datadir}/
	Environment=UPTIME_KUMA_HOST=${host}
	Environment=UPTIME_KUMA_PORT=${port}
	ExecStart=${uptimekuma_node} server/server.js
	Restart=on-failure
	RestartSec=5
	TimeoutStopSec=20
	NoNewPrivileges=yes
	$(unit_hide_keys "$user")
	PrivateTmp=yes
	ProtectSystem=strict
	ProtectHome=read-only
	ReadWritePaths=${datadir}
	ProtectKernelTunables=yes
	ProtectKernelModules=yes
	ProtectControlGroups=yes
	RestrictSUIDSGID=yes
	LockPersonality=yes

	[Install]
	WantedBy=multi-user.target
SERV
systemctl daemon-reload
echo_progress_done

if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Configuring nginx for Uptime Kuma"
    bash /etc/swizzin/scripts/nginx/uptimekuma.sh || exit 1
    systemctl reload nginx
    echo_progress_done
fi

systemctl enable -q --now uptimekuma >> "$log" 2>&1
app_must_start "Uptime Kuma" uptimekuma _uptimekuma_answers
touch /install/.uptimekuma.lock

if [[ -f /install/.nginx.lock ]]; then
    echo_success "Uptime Kuma installed, on https://<your server>:$(nginx_conf_port "$uptimekuma_nginx_conf")"
else
    echo_success "Uptime Kuma installed, on http://<your server>:${port}"
    echo_warn_open "Uptime Kuma" "http://<your server>:${port}"
fi
echo_info "Log in with your swizzin master credentials"
