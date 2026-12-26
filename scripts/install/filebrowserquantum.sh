#!/bin/bash
# FileBrowser Quantum installer

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/filebrowserquantum
. /etc/swizzin/sources/functions/filebrowserquantum

user=$(_get_master_username)
confdir="/home/${user}/.config/filebrowserquantum"
# the port of the settings box remove kept, if any
# left running by an install that failed, it would hold its own port
systemctl stop filebrowserquantum >> "$log" 2>&1
port=$(port_again "$(yaml_port "$confdir/config.yaml")" 10001 32001)

filebrowserquantum_download_latest

echo_progress_start "Configuring FileBrowser Quantum"
_as_user "$user" mkdir -p -m 700 "$confdir" || {
    echo_error "Could not create $confdir"
    exit 1
}
# kept settings go back to every address, until nginx/filebrowserquantum.sh runs, so with a login: it serves the whole home
if _as_user "$user" test -s "$confdir/config.yaml"; then
    _rewrite_file "$user" "$confdir/config.yaml" "${fbq_no_proxy[@]}" -e '/^ \+noauth: *true/d'
fi
_keep_user_conf "$user" "$confdir/config.yaml" port listen baseURL <<- YAML || exit 1
	http:
	  port: ${port}
	  listen: 0.0.0.0
	  baseURL: /
	server:
	  sources:
	    - path: /home/${user}
	      name: Home
	      config:
	        rules:
	          # not indexed nor searched, still open to browse
	          - folderPath: /.cache
	            viewable: true
	          # closed to it by unit_hide_keys: not shown, and no error at each scan
	          - folderPath: /.ssh
	          - folderPath: /.gnupg
	  database:
	    path: ${confdir}/filebrowser.sqlite
	  cacheDir: ${confdir}/cache
	auth:
	  methods:
	    password:
	      enabled: true
	      adminUsername: ${user}
	      # swizzin checks the password strength already
	      minLength: 1
YAML
_as_user "$user" chmod 700 "$confdir"

if ! fbq_set_password "$user" "$(_get_user_password "$user")"; then
    echo_warn "Could not create the FileBrowser Quantum user (see $log), run box chpasswd ${user} to retry"
fi

cat > /etc/systemd/system/filebrowserquantum.service <<- SERV
	[Unit]
	Description=FileBrowser Quantum, web file manager
	After=network.target

	[Service]
	User=${user}
	Group=${user}
	$(unit_sandbox full)
	$(unit_hide_keys "$user")
	UMask=002
	WorkingDirectory=${confdir}
	ExecStart=${fbq_bin} -c ${confdir}/config.yaml
	TimeoutStopSec=20
	Restart=on-failure

	[Install]
	WantedBy=multi-user.target
SERV
systemctl daemon-reload
echo_progress_done

nginx_app_setup filebrowserquantum "FileBrowser Quantum"

systemctl enable -q --now filebrowserquantum >> "$log" 2>&1
app_must_start "FileBrowser Quantum" filebrowserquantum _fbq_answers
touch /install/.filebrowserquantum.lock

app_installed_at "FileBrowser Quantum" /filebrowserquantum/ "$port"
echo_info "Log in with your swizzin credentials. The first start takes about a minute"
