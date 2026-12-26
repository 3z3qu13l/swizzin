#!/bin/bash
# Notifiarr behind nginx: on 127.0.0.1 only, under /notifiarr/, behind the site password and its own login

#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/notifiarr
. /etc/swizzin/sources/functions/notifiarr

master=$(_get_master_username)
port=$(notifiarr_port)
# an empty port would break nginx for every app
if [[ -z $port ]]; then
    echo_error "Could not find the Notifiarr port, Notifiarr nginx config not written"
    exit 1
fi

nginx_rewrite_stopped notifiarr root "$notifiarr_unit" "Could not move Notifiarr to 127.0.0.1" \
    sed 's/^Environment=DN_BIND_ADDR=[^:]*:/Environment=DN_BIND_ADDR=127.0.0.1:/'

# the site password stays: should its config lose the API key, Notifiarr's UI lets anyone set theirs or shut it down
nginx_app_conf /etc/nginx/apps/notifiarr.conf "Notifiarr" << NGX || exit 1
$(nginx_bare_redirect notifiarr)

location /notifiarr/ {
    include /etc/nginx/snippets/proxy-app.conf;
    proxy_pass http://127.0.0.1:${port};

    auth_basic "What's the password?";
    auth_basic_user_file /etc/htpasswd.d/htpasswd.${master};
    proxy_set_header Authorization "";
}
NGX
