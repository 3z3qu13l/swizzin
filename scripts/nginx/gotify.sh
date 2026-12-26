#!/bin/bash
# Gotify behind nginx: on 127.0.0.1 only, under /gotify/, without basic auth (Gotify has its own login and
# its apps cannot do basic auth)

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/gotify
. /etc/swizzin/sources/functions/gotify

config="$(_gotify_dir)/gotify-server.env"
port=$(sed -n 's/^GOTIFY_SERVER_PORT=\([0-9]*\)$/\1/p' "$config")
# a broken conf would keep nginx, and every app behind it, from restarting
if [[ ! $port =~ ^[0-9]+$ ]]; then
    echo_error "Gotify's port was not found in $config"
    exit 1
fi

if ! grep -q '^GOTIFY_SERVER_LISTENADDR=' "$config"; then
    # the forwarded client address is trusted from nginx only
    runuser -u "$(_get_master_username)" -- tee -a "$config" > /dev/null <<- ENV
		GOTIFY_SERVER_LISTENADDR=127.0.0.1
		GOTIFY_SERVER_TRUSTEDPROXIES=127.0.0.1
		GOTIFY_SERVER_SECURECOOKIE=true
	ENV
    systemctl try-restart gotify
fi

nginx_login_zone
# Gotify checks the Origin of the websocket (/stream) against the Host
nginx_app_conf /etc/nginx/apps/gotify.conf "Gotify" <<- NGX || exit 1
	location /gotify/ {
	    proxy_pass http://127.0.0.1:${port}/;
	    proxy_http_version 1.1;
	    proxy_set_header Host \$http_host;
	    proxy_set_header X-Real-IP \$remote_addr;
	    proxy_set_header X-Forwarded-For \$remote_addr;
	    proxy_set_header X-Forwarded-Proto \$scheme;
	    proxy_set_header Upgrade \$http_upgrade;
	    proxy_set_header Connection "upgrade";
	    # its session cookie, made for /, stays with Gotify
	    proxy_cookie_path / /gotify/;
	    proxy_buffering off;
	    auth_basic off;
	    # its API takes the password anywhere, and nothing else slows down the tries
	    limit_req zone=swizzin_basic burst=10 nodelay;
	    limit_req_status 429;
	}
NGX
