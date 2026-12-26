#!/bin/bash
# Komga installer

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/komga
. /etc/swizzin/sources/functions/komga

user=$(_get_master_username)
port=$(port 10001 32001)
config=$(_komga_config)

komga_dependencies
komga_download_latest

echo_progress_start "Configuring Komga"
_as_user "$user" mkdir -p -m 700 "$config" || {
    echo_error "Could not create $config"
    exit 1
}
# on 127.0.0.1 until the master has claimed it
_keep_user_conf "$user" "$config/application.yml" port address context-path <<- YAML || exit 1
	server:
	  port: ${port}
	  address: 127.0.0.1
	  servlet:
	    context-path: /
YAML

cat > /etc/systemd/system/komga.service <<- SERV
	[Unit]
	Description=Komga, server for comics, manga and books
	After=network.target

	[Service]
	User=${user}
	Group=${user}
	NoNewPrivileges=yes
	$(unit_hide_keys "$user")
	Environment=KOMGA_CONFIGDIR=${config}
	WorkingDirectory=${config}
	ExecStart=$(komga_java) -jar ${komga_dir}/komga.jar
	SuccessExitStatus=143
	TimeoutStopSec=30
	Restart=on-failure

	[Install]
	WantedBy=multi-user.target
SERV
systemctl daemon-reload
echo_progress_done

if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Configuring nginx for Komga"
    bash /etc/swizzin/scripts/nginx/komga.sh || exit 1
    systemctl reload nginx
    echo_progress_done
fi

# until the master has claimed it, no other local account reaches it either
firststart_guard komga "$port"
systemctl enable -q --now komga >> "$log" 2>&1
if ! _komga_wait; then
    echo_error "Komga did not start (journalctl -u komga)"
    exit 1
fi
komga_claim
claim=$?
((claim == 2)) && install_no_login komga Komga komga
touch /install/.komga.lock
# not claimed: closed, and why is said above
((claim == 0)) || exit 0

if [[ -f /install/.nginx.lock ]]; then
    echo_success "Komga installed, on /komga/"
else
    echo_success "Komga installed, on port ${port}"
    echo_warn_open Komga "http://<your server>:${port}"
fi
echo_info "Log in as $(komga_login), and add your libraries in Komga's settings: folders under /home/${user} work"
