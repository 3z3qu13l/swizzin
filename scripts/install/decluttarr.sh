#!/bin/bash
# Decluttarr installer: removes stalled and failed downloads from the queues of the *arr apps swizzin installed.
# No web page: a service, its config.yaml and its logs

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/decluttarr
. /etc/swizzin/sources/functions/decluttarr

user=$(_get_master_username)
datadir=$(_decluttarr_datadir)
conf=$datadir/config/config.yaml

if [[ ! -f /install/.sonarr.lock && ! -f /install/.radarr.lock && ! -f /install/.lidarr.lock &&
    ! -f /install/.readarr.lock && ! -f /install/.sportarr.lock ]]; then
    echo_error "Decluttarr cleans the queues of Sonarr, Radarr, Lidarr, Readarr or Sportarr: install one of them first"
    exit 1
fi

# a config kept from an earlier install stays as it is; else the *arr apps are read before anything is installed
instances=
if ! runuser -u "$user" -- test -f "$conf" && ! instances=$(decluttarr_instances); then
    echo_error "Could not read the URL and API key of Sonarr, Radarr, Lidarr, Readarr or Sportarr, Decluttarr not installed"
    exit 1
fi

apt_install python3-venv
decluttarr_download_latest

echo_progress_start "Configuring Decluttarr"
# a ~/.config made here by root would lock the master out of it
[[ -d /home/${user}/.config ]] || install -d -o "$user" -g "$user" "/home/${user}/.config"
runuser -u "$user" -- mkdir -p -m 700 "$datadir" "${conf%/*}"
if [[ -n $instances ]] && ! decluttarr_write_config "$conf" "$instances"; then
    echo_error "Could not write ${conf}"
    exit 1
fi
unset instances

cat > "$decluttarr_unit" <<- SERV
	[Unit]
	Description=Decluttarr, removes stalled and failed downloads from the *arr queues
	After=network-online.target
	Wants=network-online.target

	[Service]
	User=${user}
	Group=${user}
	# its logs name the downloads
	UMask=0077
	# Decluttarr reads ./config/config.yaml and writes ./logs/logs.txt
	WorkingDirectory=${datadir}
	ExecStart=${decluttarr_current}/venv/bin/python ${decluttarr_current}/main.py
	Restart=on-failure
	RestartSec=10
	NoNewPrivileges=yes
	PrivateTmp=yes
	PrivateDevices=yes
	ProtectSystem=strict
	ProtectHome=read-only
	ReadWritePaths=${datadir}
	ProtectKernelTunables=yes
	ProtectKernelModules=yes
	ProtectControlGroups=yes
	RestrictAddressFamilies=AF_UNIX AF_INET AF_INET6
	RestrictSUIDSGID=yes
	LockPersonality=yes

	[Install]
	WantedBy=multi-user.target
SERV
systemctl daemon-reload
echo_progress_done

echo_progress_start "Starting Decluttarr"
systemctl enable -q --now decluttarr >> "$log" 2>&1
running=yes
_decluttarr_runs || running=
echo_progress_done
touch /install/.decluttarr.lock

if [[ -z $running ]]; then
    echo_warn "Decluttarr did not keep running: check its connection to your *arr apps with journalctl -u decluttarr"
fi
echo_success "Decluttarr installed"
echo_info "It starts in test run: it only logs what it would remove (journalctl -u decluttarr). Settings: ${conf}"
