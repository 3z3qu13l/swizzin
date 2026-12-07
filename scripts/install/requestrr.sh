#!/bin/bash
# Requestrr installer: a Discord bot that sends movie, series and music requests to Sonarr, Radarr, Lidarr, Overseerr or Ombi

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/requestrr
. /etc/swizzin/sources/functions/requestrr

user=$(_get_master_username)
confdir=$(_requestrr_confdir)
port=$(port 10001 32001)
# nginx serves it under /requestrr/, nginx/requestrr.sh
host=0.0.0.0
base=/
if [[ -f /install/.nginx.lock ]]; then
    host=127.0.0.1
    base=/requestrr
fi

requestrr_download_latest

echo_progress_start "Configuring Requestrr"
# a ~/.config made here by root would lock the master out of it
[[ -d /home/${user}/.config ]] || install -d -o "$user" -g "$user" "/home/${user}/.config"
runuser -u "$user" -- mkdir -p -m 700 "$confdir"

# the registration page would give the admin account to whoever opens it first
if ! requestrr_set_password "$user" "$(_get_user_password "$user")"; then
    echo_error "Could not create the Requestrr account (see $log)"
    exit 1
fi

# Kestrel's endpoint overrides the address Requestrr binds (every address, on the port of settings.json).
# Invariant globalization: no libicu to install, Requestrr's texts come from its own locale files.
# The workstation GC: the server one keeps a heap per core, too much memory for a bot
cat > "$requestrr_unit" <<- SERV
	[Unit]
	Description=Requestrr, Discord bot for media requests
	After=network-online.target
	Wants=network-online.target

	[Service]
	User=${user}
	Group=${user}
	WorkingDirectory=${requestrr_dir}
	Environment=DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1
	Environment=DOTNET_gcServer=0
	Environment=Kestrel__Endpoints__Http__Url=http://${host}:${port}
	Environment=REQUESTRR_PORT=${port}
	Environment=REQUESTRR_BASE_URL=${base}
	ExecStart=${requestrr_dir}/Requestrr.WebApi -c ${confdir}
	Restart=on-failure
	RestartSec=5
	TimeoutStopSec=20
	NoNewPrivileges=yes
	PrivateTmp=yes
	ProtectSystem=strict
	ProtectHome=read-only
	ReadWritePaths=${confdir}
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
    echo_progress_start "Configuring nginx for Requestrr"
    bash /etc/swizzin/scripts/nginx/requestrr.sh || exit 1
    systemctl reload nginx
    echo_progress_done
fi

systemctl enable -q --now requestrr >> "$log" 2>&1
touch /install/.requestrr.lock

if [[ -f /install/.nginx.lock ]]; then
    echo_success "Requestrr installed, on /requestrr/"
else
    echo_success "Requestrr installed, on http://<your server>:${port}"
fi
echo_info "Log in with your swizzin master credentials, then enter your Discord bot token and connect Sonarr, Radarr, Lidarr, Overseerr or Ombi in Requestrr's settings"
echo_warn "Never tick \"Disable web portal authentication\" in Requestrr's settings: nothing else asks for a password on Requestrr's page, and its settings hold your Discord token and API keys"
