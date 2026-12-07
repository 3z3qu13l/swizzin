#!/bin/bash
# Notifiarr installer: the notifiarr.com client, which sends *arr, Plex and download client notifications to Discord

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/notifiarr
. /etc/swizzin/sources/functions/notifiarr

user=$(_get_master_username)
conf=$(_notifiarr_conf)
port=$(port 10001 32001)

# required: without one, Notifiarr's UI lets anyone who reaches its port, a local account included, set their own
# key or shut it down without logging in
if [[ -z $NOTIFIARR_API_KEY ]]; then
    if [[ ! -t 0 ]]; then
        echo_error "Notifiarr needs your notifiarr.com API key: run NOTIFIARR_API_KEY=<key> box install notifiarr"
        exit 1
    fi
    echo_info "Your notifiarr.com API key is in your profile on https://notifiarr.com"
    while [[ -z $NOTIFIARR_API_KEY ]]; do
        echo_query "Enter your notifiarr.com API key"
        read -r NOTIFIARR_API_KEY
    done
fi
if [[ ! $NOTIFIARR_API_KEY =~ ^[A-Za-z0-9-]{36}$ ]]; then
    echo_error "A notifiarr.com API key has 36 letters, digits and dashes"
    exit 1
fi

pass=$(_get_user_password "$user")
# _get_user_password prints nothing without /root/<user>.info: never an empty login
if [[ -z $pass ]] || ! hash=$(_notifiarr_hash "$user" "$pass"); then
    echo_error "Could not read the password of ${user}, Notifiarr not installed"
    exit 1
fi
unset pass

host=0.0.0.0
[[ -f /install/.nginx.lock ]] && host=127.0.0.1

notifiarr_download_latest

echo_progress_start "Configuring Notifiarr"
# a ~/.config made here by root would lock the master out of it
[[ -d /home/${user}/.config ]] || install -d -o "$user" -g "$user" "/home/${user}/.config"
runuser -u "$user" -- mkdir -p -m 700 "${conf%/*}"
settings=(DN_UI_PASSWORD="$hash" DN_BIND_ADDR="${host}:${port}" DN_URLBASE=/notifiarr DN_API_KEY="$NOTIFIARR_API_KEY")
# a config kept from an earlier install keeps the apps it lists
runuser -u "$user" -- test -f "$conf" || mapfile -t -O ${#settings[@]} settings < <(notifiarr_starr_settings)
if ! _notifiarr_write_config "${settings[@]}"; then
    echo_error "Could not write the Notifiarr config (see $log)"
    exit 1
fi

cat > "$notifiarr_unit" <<- SERV
	[Unit]
	Description=Notifiarr, notifiarr.com client
	After=network-online.target
	Wants=network-online.target

	[Service]
	User=${user}
	Group=${user}
	# the config it saves holds the API keys
	UMask=0077
	# takes precedence over bind_addr in notifiarr.conf; nginx/notifiarr.sh and remove/nginx.sh change it
	Environment=DN_BIND_ADDR=${host}:${port}
	# the UI saves notifiarr.conf as plain text, not bzip2, for box chpasswd to rewrite it
	Environment=DN_ENCODE_CONFIG_FILE=false
	ExecStart=${notifiarr_bin} --config ${conf}
	Restart=on-failure
	RestartSec=5
	TimeoutStopSec=20
	NoNewPrivileges=yes
	PrivateTmp=yes
	ProtectSystem=strict
	ProtectHome=read-only
	ReadWritePaths=${conf%/*}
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
    echo_progress_start "Configuring nginx for Notifiarr"
    bash /etc/swizzin/scripts/nginx/notifiarr.sh || exit 1
    systemctl reload nginx
    echo_progress_done
fi

systemctl enable -q --now notifiarr >> "$log" 2>&1
touch /install/.notifiarr.lock

if [[ -f /install/.nginx.lock ]]; then
    echo_success "Notifiarr installed, on /notifiarr/"
else
    echo_success "Notifiarr installed, on http://<your server>:${port}/notifiarr/"
fi
echo_info "Log in with your swizzin credentials"
