#!/bin/bash
# Nginx configuration for Deluge
# Author: liara
# Copyright (C) 2017 Swizzin
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.
#shellcheck source=sources/functions/deluge
. /etc/swizzin/sources/functions/deluge
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
mapfile -t users < <(_get_user_list)

if [[ -n $1 ]]; then
    users=("$1")
fi

_download_listing_conf dindex deluge.downloads torrents/deluge

{
    nginx_bare_redirect deluge
    cat << 'DRP'

location /deluge/ {
  include /etc/nginx/snippets/proxy.conf;
  auth_basic "What's the password?";
  auth_basic_user_file /etc/htpasswd;
  proxy_set_header Authorization "";
  proxy_set_header X-Deluge-Base "/deluge/";
  rewrite ^/deluge/(.*) /$1 break;
  proxy_pass http://$remote_user.deluge;
}
DRP
} | nginx_app_conf /etc/nginx/apps/deluge.conf Deluge || exit 1

for u in "${users[@]}"; do
    [[ -f /home/$u/.config/deluge/web.conf ]] || continue

    # nginx proxies over http to 127.0.0.1; any other address than all interfaces is an admin's choice, kept as is.
    # deluge-web saves its config when it stops: stopped only for a change
    addr=$(deluge_web_interface "$u")
    if [[ $addr == 0.0.0.0 || $addr == :: ]] ||
        { [[ $addr == 127.0.0.1 ]] && _as_user "$u" grep -qP '"https":\s*true' "/home/$u/.config/deluge/web.conf"; }; then
        isactive=$(systemctl is-active "deluge-web@$u")
        if [[ $isactive == "active" ]]; then
            systemctl stop "deluge-web@$u"
        fi
        deluge_web_listen "$u" 127.0.0.1 false || echo_warn "Could not make the Deluge web interface of $u listen on 127.0.0.1 over http"
        if [[ $isactive == "active" ]]; then
            systemctl start "deluge-web@$u"
        fi
    fi

    # written each time: it follows a port changed since. Read as the user and only a valid port: the file is theirs and
    # the value lands in nginx's config
    DWPORT=$(cd / && runuser -u "$u" -- grep -oP '"port":\s*\K[0-9]+' "/home/$u/.config/deluge/web.conf" | head -n 1)
    _valid_port "$DWPORT" || {
        echo_warn "No valid Deluge web port found for $u"
        continue
    }
    cat > "$(_user_nginx_conf "$u" deluge)" << DUPS
upstream $u.deluge {
  server 127.0.0.1:$DWPORT;
}
DUPS

done
