#!/bin/bash
# Seerr installer: media requests for Plex, Jellyfin and Emby, on its own HTTPS port behind nginx (it cannot run
# under a sub-path), built from its release

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/seerr
. /etc/swizzin/sources/functions/seerr
#shellcheck source=sources/functions/localguard
. /etc/swizzin/sources/functions/localguard

# its setup page makes the first visitor the admin: the site password stays in front of it until the setup is done, and
# other local accounts are kept off its port (local_guard_update)
if [[ ! -f /install/.nginx.lock ]]; then
    echo_error "Seerr needs nginx: install nginx first"
    exit 1
fi
case "$(_os_arch)" in
    amd64 | arm64) ;;
    *)
        echo_error "$(_os_arch) is not supported by Seerr"
        exit 1
        ;;
esac
user=$(_get_master_username)
datadir=$(_seerr_datadir)
port=$(port 10001 32001)

seerr_download_latest

echo_progress_start "Configuring Seerr"
if ! runuser -u "$user" -- mkdir -p -m 700 "$datadir"; then
    echo_error "Could not create ${datadir} as ${user}"
    exit 1
fi

cat > "$seerr_unit" <<- SERV
	[Unit]
	Description=Seerr, media requests
	After=network-online.target
	Wants=network-online.target

	[Service]
	User=${user}
	Group=${user}
	WorkingDirectory=${seerr_dir}
	Environment=NODE_ENV=production
	Environment=NEXT_TELEMETRY_DISABLED=1
	Environment=CONFIG_DIRECTORY=${datadir}
	Environment=HOST=127.0.0.1
	Environment=PORT=${port}
	ExecStart=${seerr_node} dist/index.js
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

# only the master, nginx and root reach its port: its first visitor would become its admin
local_guard_update seerr
# The first start writes settings.json. Seerr then trusts nginx's X-Forwarded-Proto, so its session cookie is HTTPS only
systemctl start seerr
if ! _seerr_answers; then
    echo_error "Seerr did not start (journalctl -u seerr)"
    exit 1
fi
systemctl stop seerr
if ! runuser -u "$user" -- "$seerr_node" -e '
    const fs = require("fs");
    const file = process.argv[1];
    const s = JSON.parse(fs.readFileSync(file, "utf8"));
    s.network.trustProxy = true;
    fs.writeFileSync(file, JSON.stringify(s, undefined, " "));' "$datadir/settings.json" >> "$log" 2>&1; then
    echo_error "Could not configure Seerr (see $log)"
    exit 1
fi

# Checks every minute whether the setup is done, then drops the site password and stops. A watch on settings.json
# would miss the last save when Seerr writes it twice within a second
cat > /etc/systemd/system/seerr-setup.timer <<- TIMER
	[Unit]
	Description=Checks every minute whether Seerr's setup is done

	[Timer]
	OnActiveSec=1min
	OnUnitActiveSec=1min

	[Install]
	WantedBy=timers.target
TIMER
cat > /etc/systemd/system/seerr-setup.service <<- SETUP
	[Unit]
	Description=Opens Seerr without the site password once its setup is done
	ConditionPathExists=/install/.nginx.lock

	[Service]
	# keys-visible: root runs swizzin's own functions
	Type=oneshot
	NoNewPrivileges=yes
	# with box's functions, as box runs its scripts; their colours need a terminal type
	Environment=TERM=xterm
	ExecStart=/bin/bash -c '. /etc/swizzin/sources/globals.sh && . /etc/swizzin/sources/functions/utils && . /etc/swizzin/sources/functions/seerr && seerr_open_when_setup'
SETUP
systemctl daemon-reload
echo_progress_done

echo_progress_start "Configuring nginx for Seerr"
bash /etc/swizzin/scripts/nginx/seerr.sh || exit 1
systemctl reload nginx
echo_progress_done

systemctl enable -q --now seerr >> "$log" 2>&1
seerr_setup_done || systemctl enable -q --now seerr-setup.timer >> "$log" 2>&1
touch /install/.seerr.lock

echo_success "Seerr installed, on https://<your server>:$(nginx_conf_port "$seerr_nginx_conf")"
if seerr_setup_done; then
    echo_info "Log in with your Plex, Jellyfin or Emby account"
else
    echo_info "Log in with your swizzin master credentials, then finish Seerr's setup with your Plex, Jellyfin or Emby admin account: the swizzin password is asked until then, Seerr's own login only afterwards"
fi
