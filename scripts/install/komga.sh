#!/bin/bash
# Komga installer

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/komga
. /etc/swizzin/sources/functions/komga

user=$(_get_master_username)
config=$(_komga_config)
# the port of the settings box remove kept, if any
# left running by an install that failed, it would hold its own port
systemctl stop komga >> "$log" 2>&1
port=$(port_again "$(_komga_port)" 10001 32001)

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
	$(unit_sandbox full)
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

nginx_app_setup komga Komga

# until the master has claimed it, no other local account reaches it either
firststart_guard komga "$port"
systemctl enable -q --now komga >> "$log" 2>&1
app_must_start Komga komga _komga_wait
komga_claim
claim=$?
((claim == 2)) && install_no_login komga Komga
touch /install/.komga.lock
# not claimed: closed, and why is said above
((claim == 0)) || exit 0

app_installed_at Komga /komga/ "$port"
echo_info "Log in as $(komga_login), and add your libraries in Komga's settings: folders under /home/${user} work"
