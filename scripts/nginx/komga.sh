#!/bin/bash
# Komga behind nginx: on 127.0.0.1 only, under /komga/

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/komga
. /etc/swizzin/sources/functions/komga
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx

config=$(_komga_config)
if ! port=$(_komga_port); then
    echo_error "No valid port in $config/application.yml: Komga's nginx config is not written"
    exit 1
fi

edit=(sed -e 's|^  address: .*|  address: 127.0.0.1|' -e 's|^    context-path: .*|    context-path: /komga|')
nginx_rewrite_stopped komga "$(_get_master_username)" "$config/application.yml" "Could not set Komga's address and base URL" "${edit[@]}"

nginx_app_conf /etc/nginx/apps/komga.conf "Komga" <<- NGX || exit 1
	location /komga/ {
	    proxy_pass http://127.0.0.1:${port};
	    include /etc/nginx/snippets/proxy-app.conf;
	    $(first_admin_auth "$config/.swizzin-open")
	}
NGX
