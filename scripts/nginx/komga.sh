#!/bin/bash
# Komga behind nginx: on 127.0.0.1 only, under /komga/

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/komga
. /etc/swizzin/sources/functions/komga
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx

config=$(_komga_config)
# the master's file: only a port number goes into nginx's config
port=$(_as_user "$(_get_master_username)" sed -n 's/^  port: \([0-9]*\)$/\1/p' "$config/application.yml" 2> /dev/null | head -1)
if ! _valid_port "$port"; then
    echo_error "No valid port in $config/application.yml: Komga's nginx config is not written"
    exit 1
fi

edit=(sed -e 's|^  address: .*|  address: 127.0.0.1|' -e 's|^    context-path: .*|    context-path: /komga|')
nginx_rewrite_stopped komga "$(_get_master_username)" "$config/application.yml" "Could not set Komga's address and base URL" "${edit[@]}"

# the master's nginx password stays in front until Komga is claimed (komga_claim)
if [[ -f $config/.swizzin-open ]]; then
    auth="auth_basic off;"
else
    auth="auth_basic \"What's the password?\"; auth_basic_user_file /etc/htpasswd.d/htpasswd.$(_get_master_username); proxy_set_header Authorization \"\";"
fi

nginx_app_conf /etc/nginx/apps/komga.conf "Komga" <<- NGX || exit 1
	location /komga/ {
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
