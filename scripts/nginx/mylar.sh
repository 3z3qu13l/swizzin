#!/bin/bash
# Mylar installer for Swizzin
# Author: Brett
# Copyright (C) 2021 Swizzin
#shellcheck source=sources/functions/mylar
. /etc/swizzin/sources/functions/mylar
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx

master=$(_get_master_username)
# config.ini belongs to the master: only a number may go into the conf root writes for nginx
if ! port=$(mylar_port "$master"); then
    echo_error "Mylar's http_port in /home/${master}/.config/mylar/config.ini is not a number: nginx config not written"
    exit 1
fi

conf=/home/${master}/.config/mylar/config.ini
# Mylar may write it back with a trailing slash, or quoted: right as it is
edit=(sed -r -e 's|http_host = (.*)|http_host = 127.0.0.1|g' -e '/http_root = "?\/mylar\/?"?$/!s|http_root = (.*)|http_root = /mylar|g')
# it writes its config when it stops: stopped only when there is something to change
nginx_rewrite_stopped mylar "$master" "$conf" "Could not set Mylar's address and base URL" "${edit[@]}"

# The login nginx asks goes on to Mylar, whose own basic login (the master's) checks it: one prompt
nginx_app_conf /etc/nginx/apps/mylar.conf "Mylar" << EON || exit 1
$(nginx_bare_redirect mylar)

location ^~ /mylar {
    include snippets/proxy.conf;
    proxy_pass http://127.0.0.1:${port};

    auth_basic "What's the password?";
    auth_basic_user_file /etc/htpasswd.d/htpasswd.${master};
}
EON
