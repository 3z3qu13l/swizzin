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
# a broken conf would keep nginx, and every app behind it, from restarting
if ! port=$(_gotify_port); then
    echo_error "Gotify's port was not found in $config"
    exit 1
fi

if _user_file_lacks "$(_get_master_username)" '^GOTIFY_SERVER_LISTENADDR=' "$config"; then
    # the forwarded client address is trusted from nginx only
    runuser -u "$(_get_master_username)" -- tee -a "$config" > /dev/null <<- ENV
		GOTIFY_SERVER_LISTENADDR=127.0.0.1
		GOTIFY_SERVER_TRUSTEDPROXIES=127.0.0.1
		GOTIFY_SERVER_SECURECOOKIE=true
	ENV
    systemctl try-restart gotify
fi

nginx_login_zone
nginx_app_conf /etc/nginx/apps/gotify.conf "Gotify" <<- NGX || exit 1
	location /gotify/ {
	    proxy_pass http://127.0.0.1:${port}/;
	    include /etc/nginx/snippets/proxy-app.conf;
	    # its session cookie, made for /, stays with Gotify
	    proxy_cookie_path / /gotify/;
	    auth_basic off;
	    $(nginx_error_quiet)
	    # its API takes the password anywhere, and nothing else slows down the tries
	    $(nginx_login_limit basic)
	}
NGX
