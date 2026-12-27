#!/bin/bash
# FileBrowser Quantum behind nginx: on 127.0.0.1 only, under /filebrowserquantum/

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/filebrowserquantum
. /etc/swizzin/sources/functions/filebrowserquantum

config=$(_fbq_config)
if ! port=$(yaml_port "$config"); then
    echo_error "No valid port in $config: FileBrowser Quantum's nginx config is not written"
    exit 1
fi

if _user_file_lacks "$(_get_master_username)" '^  trustProxyHeaders:' "$config"; then
    # the forwarded headers are trusted from nginx only
    nginx_rewrite_stopped filebrowserquantum "$(_get_master_username)" "$config" "Could not move FileBrowser Quantum to 127.0.0.1 under /filebrowserquantum" \
        sed -e 's|^  listen: .*|  listen: 127.0.0.1|' \
        -e 's|^  baseURL: .*|  baseURL: /filebrowserquantum/\n  trustProxyHeaders: true\n  trustedProxies:\n    - 127.0.0.1|'
fi

nginx_login_zone
nginx_app_conf /etc/nginx/apps/filebrowserquantum.conf "FileBrowser Quantum" <<- NGX || exit 1
	location /filebrowserquantum/ {
	    proxy_pass http://127.0.0.1:${port};
	    include /etc/nginx/snippets/proxy-app.conf;
	    auth_basic off;
	    $(nginx_error_quiet)

	    # setting up the second factor takes the password, without the limits of its login
	    location ~* ^/filebrowserquantum/api/auth/otp/generate {
	        $(nginx_login_limit login)
	        proxy_pass http://127.0.0.1:${port};
	    }
	}
NGX
