#!/bin/bash
# Superstation IPTV installer: an IPTV player, TV guide and recorder in the browser, on its own port (it cannot
# run under a sub-path)

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/superstation
. /etc/swizzin/sources/functions/superstation

user=$(_get_master_username)
datadir=$(_superstation_datadir)
# a reinstall keeps the site password the household already has
pass=$(cat "$superstation_password_file" 2> /dev/null)
if [[ -z $pass ]]; then
    pass=$(openssl rand -hex 16) || exit 1
    (umask 077 && printf '%s\n' "$pass" > "$superstation_password_file")
fi
port=$(port 10001 32001)
# nginx serves it on its own HTTPS port, nginx/superstation.sh
host=0.0.0.0
trust_proxy=0
if [[ -f /install/.nginx.lock ]]; then
    host=127.0.0.1
    # the client address and https come from nginx's headers, for the sign-in limits and the cookie
    trust_proxy=1
fi

# ffmpeg records, and converts the streams a browser cannot play
apt_install ffmpeg
superstation_download_latest

echo_progress_start "Configuring Superstation"
runuser -u "$user" -- mkdir -p -m 700 "$datadir"

# the setup page would let whoever opens it first choose the site password
if ! superstation_set_password "$user" "$pass"; then
    echo_error "Could not set the Superstation password (see $log)"
    exit 1
fi

cat > "$superstation_unit" <<- SERV
	[Unit]
	Description=Superstation IPTV, player, TV guide and recorder
	After=network-online.target
	Wants=network-online.target

	[Service]
	User=${user}
	Group=${user}
	WorkingDirectory=${superstation_dir}
	Environment=NODE_ENV=production
	Environment=DATA_DIR=${datadir}
	Environment=HOST=${host}
	Environment=PORT=${port}
	Environment=TRUST_PROXY=${trust_proxy}
	ExecStart=${superstation_node} server.js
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
    echo_progress_start "Configuring nginx for Superstation"
    bash /etc/swizzin/scripts/nginx/superstation.sh || exit 1
    systemctl reload nginx
    echo_progress_done
fi

systemctl enable -q --now superstation >> "$log" 2>&1
app_must_start Superstation superstation _superstation_answers
touch /install/.superstation.lock

if [[ -f /install/.nginx.lock ]]; then
    echo_success "Superstation installed, on https://<your server>:$(nginx_conf_port "$superstation_nginx_conf")"
else
    echo_success "Superstation installed, on http://<your server>:${port}"
    echo_warn_open Superstation "http://<your server>:${port}"
fi
echo_info "The site password, shared with everyone who watches, is in ${superstation_password_file} (cat ${superstation_password_file}); the first profile you create is the admin"
echo_info "To fill it, add IPTV lists (M3U playlists): public ones by country, language or category are at https://github.com/iptv-org/iptv/blob/master/PLAYLISTS.md"
