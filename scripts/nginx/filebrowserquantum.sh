#!/bin/bash
# FileBrowser Quantum behind nginx: on 127.0.0.1 only, under /filebrowserquantum/

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/filebrowserquantum
. /etc/swizzin/sources/functions/filebrowserquantum

config=$(_fbq_config)
# the master's file: only a port number goes into nginx's config
port=$(_as_user "$(_get_master_username)" sed -n 's/^  port: \([0-9]*\)$/\1/p' "$config" 2> /dev/null | head -1)
if ! _valid_port "$port"; then
    echo_error "No valid port in $config: FileBrowser Quantum's nginx config is not written"
    exit 1
fi

if ! grep -q '^  trustProxyHeaders:' "$config"; then
    # the forwarded headers are trusted from nginx only
    nginx_rewrite_stopped filebrowserquantum "$(_get_master_username)" "$config" "Could not move FileBrowser Quantum to 127.0.0.1 under /filebrowserquantum" \
        sed -e 's|^  listen: .*|  listen: 127.0.0.1|' \
        -e 's|^  baseURL: .*|  baseURL: /filebrowserquantum/\n  trustProxyHeaders: true\n  trustedProxies:\n    - 127.0.0.1|'
fi

nginx_login_zone
nginx_app_conf /etc/nginx/apps/filebrowserquantum.conf "FileBrowser Quantum" <<- NGX || exit 1
	location /filebrowserquantum/ {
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
	    auth_basic off;

	    # setting up the second factor takes the password, without the limits of its login
	    location ~* ^/filebrowserquantum/api/auth/otp/generate {
	        limit_req zone=swizzin_login burst=10 nodelay;
	        limit_req_status 429;
	        proxy_pass http://127.0.0.1:${port};
	    }
	}
NGX
