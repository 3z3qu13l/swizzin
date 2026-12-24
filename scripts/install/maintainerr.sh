#!/bin/bash
# Maintainerr installer: rules that clean unwatched media out of Plex, Jellyfin and Emby through Sonarr and Radarr,
# under /maintainerr/ behind nginx, built from its release

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/maintainerr
. /etc/swizzin/sources/functions/maintainerr

# Maintainerr has no login: the site password is the only one, so it listens on a socket only nginx and the master reach
if [[ ! -f /install/.nginx.lock ]]; then
    echo_error "Maintainerr needs nginx: it has no login of its own, nginx's site password guards it. Install nginx first"
    exit 1
fi
case "$(_os_arch)" in
    amd64 | arm64) ;;
    *)
        echo_error "$(_os_arch) is not supported by Maintainerr"
        exit 1
        ;;
esac
user=$(_get_master_username)
datadir=$(_maintainerr_datadir)

maintainerr_download_latest

echo_progress_start "Configuring Maintainerr"
if ! _as_user "$user" mkdir -p -m 700 "$datadir"; then
    echo_error "Could not create ${datadir} as ${user}"
    exit 1
fi

# The socket's folder is the master's, group www-data, setgid: the socket gets group www-data (nginx), and no other
# account can reach it. Not a RuntimeDirectory=, which systemd gives back to the master's group before each start
echo "d ${maintainerr_socket%/*} 2750 ${user} www-data -" > "$maintainerr_tmpfiles"
systemd-tmpfiles --create "$maintainerr_tmpfiles" >> "$log" 2>&1

# TELEMETRY=off: no weekly usage report, whatever its settings page says. A socket left by a crash would stop the next start
cat > "$maintainerr_unit" <<- SERV
	[Unit]
	Description=Maintainerr, media library cleanup
	After=network-online.target
	Wants=network-online.target

	[Service]
	User=${user}
	Group=${user}
	WorkingDirectory=${maintainerr_dir}/apps/server
	EnvironmentFile=${maintainerr_dir}/build.env
	Environment=NODE_ENV=production
	Environment=DATA_DIR=${datadir}
	Environment=UI_PORT=${maintainerr_socket}
	Environment=BASE_PATH=${maintainerr_base}
	Environment=TELEMETRY=off
	Environment=UV_USE_IO_URING=0
	ExecStartPre=/bin/rm -f ${maintainerr_socket}
	UMask=0007
	ExecStart=${maintainerr_node} dist/main
	Restart=on-failure
	RestartSec=5
	TimeoutStopSec=20
	NoNewPrivileges=yes
	$(unit_hide_keys "$user")
	PrivateTmp=yes
	ProtectSystem=strict
	ProtectHome=read-only
	ReadWritePaths=${datadir} ${maintainerr_socket%/*}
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

echo_progress_start "Configuring nginx for Maintainerr"
bash /etc/swizzin/scripts/nginx/maintainerr.sh || exit 1
systemctl reload nginx
echo_progress_done

# restart: a second run picks up the unit it just wrote
systemctl enable -q maintainerr >> "$log" 2>&1
systemctl restart maintainerr
if ! _maintainerr_answers; then
    echo_error "Maintainerr did not start (journalctl -u maintainerr)"
    exit 1
fi
touch /install/.maintainerr.lock

echo_success "Maintainerr installed, on https://<your server>/maintainerr/"
echo_info "Log in with your swizzin master credentials, then connect Plex, Jellyfin or Emby, Sonarr and Radarr in its settings"
