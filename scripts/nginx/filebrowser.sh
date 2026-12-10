#!/usr/bin/env bash
#
username="$(cut -d: -f1 < /root/.master.info)"
#
if [[ -n "$1" && ! -f /install/.filebrowser.lock ]]; then
    port="$1"
    _as_user "${username}" "/home/${username}/bin/filebrowser" config set -a "127.0.0.1" -b "/filebrowser" -d "/home/${username}/.config/Filebrowser/filebrowser.db" > /dev/null 2>&1
fi
#
if [[ -z "$1" && -f /install/.filebrowser.lock ]]; then
    # it locks its database while it runs: already on 127.0.0.1, it is left running on the port it listens on
    # by its pid: FileBrowser Quantum's binary has the same name
    pid=$(systemctl show -p MainPID --value filebrowser)
    port=$(ss -Htlnp | awk -v p="pid=${pid}," '$4 ~ /^127\.0\.0\.1:[0-9]+$/ && index($0, p) {sub(/.*:/, "", $4); print $4; exit}')
    if [[ -z $port ]]; then
        active=$(systemctl is-active filebrowser)
        systemctl stop filebrowser
        port="$(_as_user "${username}" "/home/${username}/bin/filebrowser" config cat -d "/home/${username}/.config/Filebrowser/filebrowser.db" 2>> "$log" | grep 'Port:' | awk '{ print $2 }')"
        _as_user "${username}" "/home/${username}/bin/filebrowser" config set -a "127.0.0.1" -b "/filebrowser" -d "/home/${username}/.config/Filebrowser/filebrowser.db" > /dev/null 2>&1
        if [[ $active == "active" ]]; then
            systemctl start filebrowser
        fi
    fi
fi
# the database belongs to the master: only a number may go into the conf root writes for nginx
if [[ ! $port =~ ^[0-9]+$ ]]; then
    echo_error "File Browser's port is not a number: nginx config not written"
    exit 1
fi
#
cat > /etc/nginx/apps/filebrowser.conf <<- NGINGCONF
	location /filebrowser {
	    proxy_pass https://127.0.0.1:${port}/filebrowser;
	    #
	    proxy_pass_request_headers on;
	    #
	    proxy_set_header Host \$host;
	    #
	    proxy_http_version 1.1;
	    #
	    proxy_set_header X-Real-IP \$remote_addr;
	    proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
	    proxy_set_header X-Forwarded-Proto \$scheme;
	    proxy_set_header X-Forwarded-Protocol \$scheme;
	    proxy_set_header X-Forwarded-Host \$http_host;
	    #
	    proxy_set_header Upgrade \$http_upgrade;
	    proxy_set_header Connection \$http_connection;
	    #
	    proxy_set_header X-Forwarded-Ssl on;
	    #
	    proxy_redirect off;
	    proxy_buffering off;
	    auth_basic off;
	}
NGINGCONF
