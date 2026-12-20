#!/bin/bash
# Gotify installer: push notification server, for the master

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/gotify
. /etc/swizzin/sources/functions/gotify

user=$(_get_master_username)
port=$(port 10001 32001)
confdir=$(_gotify_dir)

apt_install unzip sqlite3
gotify_download_latest

echo_progress_start "Configuring Gotify"
_as_user "$user" mkdir -p -m 700 "$confdir" || {
    echo_error "Could not create $confdir"
    exit 1
}
# written as the master: root never follows a link planted in their home
# shellcheck disable=SC2016 # $1 expands in that shell
runuser -u "$user" -- sh -c 'umask 077 && cat > "$1"' sh "$confdir/gotify-server.env" <<- ENV
	# Settings: https://github.com/gotify/server/blob/master/gotify-server.env.example
	GOTIFY_SERVER_PORT=${port}
	GOTIFY_DATABASE_CONNECTION=${confdir}/gotify.db
	GOTIFY_UPLOADEDIMAGESDIR=${confdir}/images
	GOTIFY_PLUGINSDIR=${confdir}/plugins
	# Only used if the database is ever created without any account: Gotify would make admin/admin otherwise.
	# box chpasswd sets the password of this account
	GOTIFY_DEFAULTUSER_NAME=${user}
	GOTIFY_DEFAULTUSER_PASS=$(openssl rand -hex 16)
ENV

if ! gotify_set_password "$user" "$(_get_user_password "$user")"; then
    echo_warn "Could not create the Gotify user (see $log), run box chpasswd ${user} to retry"
fi

cat > /etc/systemd/system/gotify.service <<- SERV
	[Unit]
	Description=Gotify, push notification server
	After=network.target

	[Service]
	User=${user}
	Group=${user}
	UMask=077
	Environment=GOTIFY_CONFIG_FILE=${confdir}/gotify-server.env
	WorkingDirectory=${confdir}
	ExecStart=${gotify_bin} serve
	Restart=on-failure
	NoNewPrivileges=yes
	CapabilityBoundingSet=
	PrivateTmp=yes
	PrivateDevices=yes
	ProtectSystem=strict
	ProtectHome=tmpfs
	BindPaths=${confdir}
	ProtectKernelTunables=yes
	ProtectKernelModules=yes
	ProtectKernelLogs=yes
	ProtectControlGroups=yes
	ProtectClock=yes
	ProtectHostname=yes
	RestrictAddressFamilies=AF_INET AF_INET6 AF_UNIX
	RestrictNamespaces=yes
	RestrictRealtime=yes
	RestrictSUIDSGID=yes
	LockPersonality=yes
	SystemCallArchitectures=native
	SystemCallFilter=@system-service
	SystemCallErrorNumber=EPERM

	[Install]
	WantedBy=multi-user.target
SERV
systemctl daemon-reload
echo_progress_done

if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Configuring nginx for Gotify"
    bash /etc/swizzin/scripts/nginx/gotify.sh || exit 1
    systemctl reload nginx
    echo_progress_done
fi

systemctl enable -q --now gotify >> "$log" 2>&1
if ! _gotify_answers; then
    echo_error "Gotify did not start (journalctl -u gotify)"
    exit 1
fi
touch /install/.gotify.lock

if [[ -f /install/.nginx.lock ]]; then
    echo_success "Gotify installed, on /gotify/"
else
    echo_success "Gotify installed, on port ${port}"
    echo_warn_open Gotify "http://<your server>:${port}"
fi
echo_info "Log in with your swizzin credentials. Apps and scripts send messages with an application token made in Gotify"
