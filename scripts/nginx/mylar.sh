#!/bin/bash
# Mylar installer for Swizzin
# Author: Brett
# Copyright (C) 2021 Swizzin
#shellcheck source=sources/functions/mylar
. /etc/swizzin/sources/functions/mylar

mylar_owner="$(swizdb get mylar/owner)"
# config.ini belongs to the user: only a number may go into the conf root writes for nginx
if ! port=$(mylar_port "$mylar_owner"); then
    echo_error "Mylar's http_port in /home/${mylar_owner}/.config/mylar/config.ini is not a number: nginx config not written"
    exit 1
fi

[[ -f /install/.mylar.lock ]] && systemctl stop -q mylar
sed -r 's|http_host = (.*)|http_host = 127.0.0.1|g' -i "/home/${mylar_owner}/.config/mylar/config.ini"
sed -r 's|http_root = (.*)|http_root = /mylar|g' -i "/home/${mylar_owner}/.config/mylar/config.ini"
[[ -f /install/.mylar.lock ]] && systemctl -q start mylar

cat > /etc/nginx/apps/mylar.conf << EON
location ^~ /mylar {
    include snippets/proxy.conf;
    proxy_pass http://127.0.0.1:${port};

    auth_basic "What's the password?";
    auth_basic_user_file /etc/htpasswd.d/htpasswd.${mylar_owner};
}
EON
