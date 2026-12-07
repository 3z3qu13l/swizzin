#!/bin/bash
# Sportarr installer: the *arr for sports events, from its self-contained .NET release

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/sportarr
. /etc/swizzin/sources/functions/sportarr

user=$(_get_master_username)
pass=$(_get_user_password "$user")
datadir=$(_sportarr_datadir)
port=$(port 10001 32001)

# without a password the login would accept none
if [[ -z $pass ]]; then
    echo_error "No password found for ${user} in /root/${user}.info"
    exit 1
fi

apt_install_icu
sportarr_download_latest

echo_progress_start "Configuring Sportarr"
# a ~/.config made here by root would lock the master out of it
[[ -d /home/${user}/.config ]] || install -d -o "$user" -g "$user" "/home/${user}/.config"
runuser -u "$user" -- mkdir -p -m 700 "$datadir"
# Sportarr fills in the other settings on its first start. Basic: the master's login, which nginx passes on.
# Its updates only check GitHub, box upgrade sportarr installs them
sportarr_write_config "$user" "$datadir/config.xml" <<- XML || exit 1
	<Config>
	  <BindAddress>*</BindAddress>
	  <Port>${port}</Port>
	  <UrlBase></UrlBase>
	  <AuthenticationMethod>Basic</AuthenticationMethod>
	  <AuthenticationRequired>Enabled</AuthenticationRequired>
	  <UpdateMechanism>External</UpdateMechanism>
	  <SendAnonymousUsageData>false</SendAnonymousUsageData>
	</Config>
XML
if ! sportarr_set_password "$user" "$pass"; then
    echo_error "Could not write the Sportarr login (see $log)"
    exit 1
fi

cat > /etc/systemd/system/sportarr.service <<- SERV
	[Unit]
	Description=Sportarr, sports PVR
	After=network-online.target
	Wants=network-online.target

	[Service]
	User=${user}
	Group=${user}
	UMask=002
	WorkingDirectory=${datadir}
	# not -data=, which Sportarr 4.1.12 crashes on
	Environment=Sportarr__DataPath=${datadir}
	# its ASP.NET keys (~/.aspnet) go with its data
	Environment=HOME=${datadir}
	# one garbage collector heap instead of one per core: about 120 MB less at rest
	Environment=DOTNET_gcServer=0
	Environment=DOTNET_CLI_TELEMETRY_OPTOUT=1
	# without a login in config.xml (a cut file, the method set to None) Sportarr would open to everyone
	ExecStartPre=/usr/bin/grep -qiE "<AuthenticationMethod>(Basic|Forms)</AuthenticationMethod>" ${datadir}/config.xml
	ExecStart=${sportarr_dir}/Sportarr
	Restart=on-failure
	RestartSec=5
	TimeoutStopSec=20
	NoNewPrivileges=yes
	PrivateTmp=yes
	ProtectSystem=full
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
    echo_progress_start "Configuring nginx for Sportarr"
    bash /etc/swizzin/scripts/nginx/sportarr.sh || exit 1
    systemctl reload nginx
    echo_progress_done
fi

echo_progress_start "Starting Sportarr"
systemctl enable -q --now sportarr >> "$log" 2>&1
if ! sportarr_answers; then
    echo_error "Sportarr did not start (journalctl -u sportarr)"
    exit 1
fi
echo_progress_done
touch /install/.sportarr.lock

if [[ -f /install/.nginx.lock ]]; then
    echo_success "Sportarr installed, on /sportarr/"
else
    echo_success "Sportarr installed, on http://<your server>:${port}"
    sportarr_warn_no_nginx
fi
echo_info "Log in with your swizzin master credentials. Its API (Prowlarr, download clients) takes the API key in Settings > General"
command -v ffprobe > /dev/null || echo_info "Sportarr reads media files and records with ffmpeg: box install ffmpeg"
