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
    while_stopped kavita _kavita_set '.IpAddresses = "127.0.0.1" | .BaseUrl = "/kavita/"' ||
        echo_warn "Could not move Kavita to 127.0.0.1 under /kavita/ (see $log)"
fi

# no-login-limit: Kavita locks an account for 10 minutes after 5 wrong passwords
nginx_app_conf /etc/nginx/apps/kavita.conf "Kavita" <<- NGX || exit 1
	location /kavita/ {
	    proxy_pass http://127.0.0.1:${port};
	    include /etc/nginx/snippets/proxy-app.conf;
	    $(first_admin_auth "$kavita_dir/config/.swizzin-open")
	}
NGX
