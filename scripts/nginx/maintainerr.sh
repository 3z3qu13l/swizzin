#!/bin/bash
# Maintainerr behind nginx: on its socket, under /maintainerr/, behind the site password

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/maintainerr
. /etc/swizzin/sources/functions/maintainerr

master=$(_get_master_username)
# an auth_basic_user_file without a name would take the whole nginx down
if [[ -z $master ]]; then
    echo_error "Could not find the master, Maintainerr nginx config not written"
    exit 1
fi

# Maintainerr has no login: the site password is the only one, on its API too. Its live updates are server-sent events
cat > /etc/nginx/apps/maintainerr.conf <<- NGX
	location ${maintainerr_base}/ {
	    proxy_pass http://unix:${maintainerr_socket}:;
	    proxy_http_version 1.1;
	    proxy_set_header Host \$host;
	    proxy_set_header X-Real-IP \$remote_addr;
	    proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
	    proxy_set_header X-Forwarded-Proto \$scheme;
	    proxy_set_header Connection "";
	    proxy_buffering off;
	    proxy_read_timeout 1h;
	    auth_basic "What's the password?";
	    auth_basic_user_file /etc/htpasswd.d/htpasswd.${master};
	}
NGX
