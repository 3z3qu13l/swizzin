#!/bin/bash
# Maintainerr behind nginx: on its socket, under /maintainerr/, behind the site password

#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/maintainerr
. /etc/swizzin/sources/functions/maintainerr

master=$(_get_master_username)
# an auth_basic_user_file without a name would take the whole nginx down
if [[ -z $master ]]; then
    echo_error "Could not find the master, Maintainerr nginx config not written"
    exit 1
fi

# Maintainerr has no login: the site password is the only one, on its API too. Its live updates are server-sent events
nginx_app_conf /etc/nginx/apps/maintainerr.conf "Maintainerr" <<- NGX || exit 1
	$(nginx_bare_redirect "${maintainerr_base#/}")

	location ${maintainerr_base}/ {
	    include /etc/nginx/snippets/proxy-app.conf;
	    proxy_pass http://unix:${maintainerr_socket}:;
	    proxy_read_timeout 1h;
	    auth_basic "What's the password?";
	    auth_basic_user_file /etc/htpasswd.d/htpasswd.${master};
	    proxy_set_header Authorization "";
	}
NGX
