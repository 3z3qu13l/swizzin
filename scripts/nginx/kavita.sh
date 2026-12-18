#!/bin/bash
# Kavita behind nginx: on 127.0.0.1 only, under /kavita/

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/kavita
. /etc/swizzin/sources/functions/kavita

port=$(kavita_port) || {
    echo_error "Could not read Kavita's port from $kavita_settings"
    exit 1
}

if ! _as_user "$(_get_master_username)" jq -e '.IpAddresses == "127.0.0.1" and .BaseUrl == "/kavita/"' "$kavita_settings" > /dev/null 2>&1; then
    active=$(systemctl is-active kavita)
    [[ $active == "active" ]] && systemctl stop kavita
    _kavita_set '.IpAddresses = "127.0.0.1" | .BaseUrl = "/kavita/"' || echo_warn "Could not move Kavita to 127.0.0.1 under /kavita/ (see $log)"
    if [[ $active == "active" ]]; then
        systemctl start kavita
    fi
fi

# the master's nginx password stays in front until Kavita has an admin (kavita_create_admin)
if [[ -f $kavita_dir/config/.swizzin-open ]]; then
    auth="auth_basic off;"
else
    auth="auth_basic \"What's the password?\"; auth_basic_user_file /etc/htpasswd.d/htpasswd.$(_get_master_username); proxy_set_header Authorization \"\";"
fi

nginx_app_conf /etc/nginx/apps/kavita.conf "Kavita" <<- NGX || exit 1
	location /kavita/ {
	    proxy_pass http://127.0.0.1:${port};
	    proxy_http_version 1.1;
	    proxy_set_header Host \$host;
	    proxy_set_header X-Real-IP \$remote_addr;
	    proxy_set_header X-Forwarded-For \$remote_addr;
	    proxy_set_header X-Forwarded-Proto \$scheme;
	    proxy_set_header Upgrade \$http_upgrade;
	    proxy_set_header Connection \$http_connection;
	    proxy_buffering off;
	    client_max_body_size 0;
	    ${auth}
	}
NGX
