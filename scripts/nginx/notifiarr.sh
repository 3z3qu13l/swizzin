#!/bin/bash
# Notifiarr behind nginx: on 127.0.0.1 only, under /notifiarr/, behind the site password and its own login

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/notifiarr
. /etc/swizzin/sources/functions/notifiarr

master=$(_get_master_username)
port=$(notifiarr_port)
# an empty port would break nginx for every app
if [[ -z $port ]]; then
    echo_error "Could not find the Notifiarr port, Notifiarr nginx config not written"
    exit 1
fi

# the site password stays: should its config lose the API key, Notifiarr's UI lets anyone set theirs or shut it down
cat > /etc/nginx/apps/notifiarr.conf << NGX
location /notifiarr/ {
    proxy_pass http://127.0.0.1:${port};
    proxy_http_version 1.1;
    proxy_set_header Host \$http_host;
    proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto \$scheme;
    proxy_set_header Upgrade \$http_upgrade;
    proxy_set_header Connection \$http_connection;

    auth_basic "What's the password?";
    auth_basic_user_file /etc/htpasswd.d/htpasswd.${master};
}
NGX

notifiarr_listen 127.0.0.1
