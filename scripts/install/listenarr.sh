#!/bin/bash
# Listenarr installer: audiobook manager like Sonarr, on its own port (it cannot run under a sub-path)

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/listenarr
. /etc/swizzin/sources/functions/listenarr

# upstream builds no other Linux architecture, and a source build needs the .NET SDK and Node.js
if [[ $(_os_arch) != amd64 ]]; then
    echo_error "Listenarr publishes a Linux build for amd64 only, not for $(_os_arch)"
    exit 1
fi

user=$(_get_master_username)
datadir=$(_listenarr_datadir)
port=$(port 10001 32001)
# nginx serves it on its own HTTPS port, nginx/listenarr.sh
host=0.0.0.0
[[ -f /install/.nginx.lock ]] && host=127.0.0.1

apt_install unzip python3
# .NET's text handling: the build does not run without it, and its language and accent matching need it
apt_install_icu
listenarr_download

echo_progress_start "Configuring Listenarr"
runuser -u "$user" -- mkdir -p -m 700 "$datadir" "$datadir/config"
# the login is on from the first start: Listenarr is open to anyone without it. It generates its API key
if [[ ! -f $datadir/config/config.json ]]; then
    runuser -u "$user" -- tee "$datadir/config/config.json" > /dev/null <<- JSON
		{
		  "AuthenticationRequired": "true"
		}
	JSON
fi

cat > "$listenarr_unit" <<- SERV
	[Unit]
	Description=Listenarr, audiobook manager
	After=network-online.target
	Wants=network-online.target

	[Service]
	User=${user}
	Group=${user}
	UMask=002
	WorkingDirectory=${datadir}
	Environment=LISTENARR_CONTENT_ROOT=${datadir}
	# the web UI stays with the code, out of the content root
	Environment=ASPNETCORE_WEBROOT=${listenarr_dir}/wwwroot
	# the workstation garbage collector: about 40 MB less than ASP.NET's default server one, for one user
	Environment=DOTNET_gcServer=0
	Environment=ASPNETCORE_URLS=http://${host}:${port}
	ExecStart=${listenarr_dir}/Listenarr.Api
	Restart=on-failure
	RestartSec=5
	TimeoutStopSec=20
	NoNewPrivileges=yes
	$(unit_hide_keys "$user")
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

echo_progress_start "Starting Listenarr, it creates its database"
# it has no account until the install has made the master's: one found before that is someone else's, unless Listenarr's
# data was kept
[[ -f $datadir/config/database/listenarr.db ]] || swizdb set listenarr/new yes
firststart_offline listenarr "$port"
systemctl enable -q --now listenarr >> "$log" 2>&1
if ! _listenarr_answers; then
    echo_error "Listenarr did not start (journalctl -u listenarr)"
    exit 1
fi
echo_progress_done

if swizdb get listenarr/new > /dev/null 2>&1 && ! listenarr_no_account; then
    echo_warn "Listenarr has an account that swizzin did not make: delete ${datadir} before you install it again"
    install_no_login listenarr Listenarr listenarr
fi
listenarr_set_password "$user" "$(_get_user_password "$user")" || install_no_login listenarr Listenarr listenarr
swizdb clear listenarr/new > /dev/null 2>&1
# after its account: its API has no site password
if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Configuring nginx for Listenarr"
    bash /etc/swizzin/scripts/nginx/listenarr.sh || exit 1
    systemctl reload nginx
    echo_progress_done
fi
firststart_online listenarr
touch /install/.listenarr.lock

if [[ -f /install/.nginx.lock ]]; then
    echo_success "Listenarr installed, on https://<your server>:$(nginx_conf_port "$listenarr_nginx_conf")"
    echo_info "Log in with your swizzin master credentials, to the site then to Listenarr. Apps use its API key (Settings) instead of the site password"
else
    echo_success "Listenarr installed, on http://<your server>:${port}"
    echo_info "Log in with your swizzin master credentials. Apps use its API key (Settings)"
fi
echo_info "Keep Listenarr's login on: box test listenarr fails when it is off. Listenarr is beta software, upstream publishes test builds only"
