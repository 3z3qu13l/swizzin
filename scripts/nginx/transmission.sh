#!/bin/bash
# nginx setup for transmission
# by liara for swizzin
# copyright 2020 swizzin.ltd

mapfile -t users < <(_get_user_list)
#shellcheck source=sources/functions/transmission
. /etc/swizzin/sources/functions/transmission
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx

_download_listing_conf tmsindex transmission.downloads transmission/downloads

for u in "${users[@]}"; do
    # nginx is now the way in: the web interface no longer answers on every address. It saves its settings when it
    # stops: stopped only for a change
    if [[ -f /home/${u}/.config/transmission-daemon/settings.json && $(transmission_setting "$u" rpc-bind-address) != 127.0.0.1 ]]; then
        while_stopped "transmission@$u" transmission_set "$u" rpc-bind-address 127.0.0.1 ||
            echo_warn "Could not make the Transmission web interface of $u listen on 127.0.0.1 only"
    fi
    # written each time: it follows a port changed since. Only a number goes into nginx's config: the user writes the file
    port=$(transmission_setting "$u" rpc-port)
    if ! _valid_port "$port"; then
        echo_warn "The Transmission port of $u is not a number, its web interface is not set up"
    else
        nginx_user_upstream "$u" transmission "$port"
    fi
done

# The login nginx asks goes on to each user's Transmission, whose RPC login (the user's) checks it: one prompt
nginx_app_conf /etc/nginx/apps/transmission.conf "Transmission" << TCONF || exit 1
location /transmission {
    return 301 /transmission/web/;
}

location /transmission/ {
    proxy_set_header X-Real-IP \$remote_addr;
    proxy_set_header X-Forwarded-For \$remote_addr;
    proxy_set_header Host \$http_host;
    proxy_set_header X-NginX-Proxy true;
    proxy_http_version 1.1;
    proxy_set_header Connection "";
    proxy_pass_header X-Transmission-Session-Id;
    auth_basic "What's the password?";
    auth_basic_user_file /etc/htpasswd;
    proxy_pass http://\$remote_user.transmission;
}
TCONF
