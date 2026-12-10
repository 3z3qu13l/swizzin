#!/bin/bash
# Mylar installer for Swizzin
# Author: Brett
# Copyright (C) 2021 Swizzin
#shellcheck source=sources/functions/mylar
. /etc/swizzin/sources/functions/mylar
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx

mylar_owner="$(swizdb get mylar/owner)"
# config.ini belongs to the user: only a number may go into the conf root writes for nginx
if ! port=$(mylar_port "$mylar_owner"); then
    echo_error "Mylar's http_port in /home/${mylar_owner}/.config/mylar/config.ini is not a number: nginx config not written"
    exit 1
fi

conf=/home/${mylar_owner}/.config/mylar/config.ini
# Mylar may write it back with a trailing slash, or quoted: right as it is
edit=(sed -r -e 's|http_host = (.*)|http_host = 127.0.0.1|g' -e '/http_root = "?\/mylar\/?"?$/!s|http_root = (.*)|http_root = /mylar|g')
# it writes its config when it stops: stopped only when there is something to change
if nginx_filter_changes "$mylar_owner" "$conf" "${edit[@]}"; then
    active=$(systemctl is-active mylar)
    [[ $active == "active" ]] && systemctl stop -q mylar
    _rewrite_file "$mylar_owner" "$conf" "${edit[@]}" || echo_warn "Could not set Mylar's address and base URL (see $log)"
    if [[ $active == "active" ]]; then
        systemctl -q start mylar
    fi
fi

cat > /etc/nginx/apps/mylar.conf << EON
location ^~ /mylar {
    include snippets/proxy.conf;
    proxy_pass http://127.0.0.1:${port};

    auth_basic "What's the password?";
    auth_basic_user_file /etc/htpasswd.d/htpasswd.${mylar_owner};
}
EON
