#! /bin/bash
# Netdata nginx proxy installer
# Author: liara
# Copyright (C) 2017 Swizzin
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.
#shellcheck source=sources/functions/netdata
. /etc/swizzin/sources/functions/netdata

user=$(cut -d: -f1 < /root/.master.info)
isactive=$(systemctl is-active netdata)

if [[ ! -f /etc/nginx/apps/netdata.conf ]]; then
    cat > /etc/nginx/apps/netdata.conf << NET
location /netdata {
  return 301 /netdata/;
}

location ~ ^/netdata/(?<ndpath>.*) {
  proxy_redirect off;
  proxy_set_header Host \$host;

  proxy_set_header X-Forwarded-Host \$host;
  proxy_set_header X-Forwarded-Server \$host;
  proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
  proxy_http_version 1.1;
  proxy_pass_request_headers on;
  proxy_set_header Connection "keep-alive";
  proxy_store off;
  proxy_pass http://127.0.0.1:19999/\$ndpath\$is_args\$args;
  auth_basic "What's the password?";
  auth_basic_user_file /etc/htpasswd.d/htpasswd.${user};

  gzip on;
  gzip_proxied any;
  gzip_types *;
}
NET
    #shellcheck source=sources/functions/utils
    . /etc/swizzin/sources/functions/utils
    nginx_reload
fi
# Behind nginx netdata only answers on 127.0.0.1, or it shows the server's state to the network without a password.
# Netdata 2.x ships no netdata.conf: it runs on built-in defaults and reads only the settings a netdata.conf overrides
if ! conf=$(netdata_conf); then
    echo_error "Netdata's configuration directory was not found: netdata still answers the network on port 19999"
    exit 1
fi
bind=$(netdata_web_bind "$conf")
if [[ $bind != "127.0.0.1" ]]; then
    [[ -n $bind ]] && echo_warn "Netdata's [web] bind to was \"$bind\" in $conf, now 127.0.0.1"
    if ! netdata_web_bind_local "$conf" || [[ $(netdata_web_bind "$conf") != "127.0.0.1" ]]; then
        echo_error "Could not write \"bind to = 127.0.0.1\" in [web] of $conf: netdata still answers the network on port 19999"
        exit 1
    fi
    [[ $isactive == "active" ]] && systemctl restart netdata
fi
if [[ $isactive == "active" ]]; then
    # two config directories, or a setting netdata ignores, would leave it on every address
    if ! netdata_listens_local; then
        echo_error "Netdata does not listen on 127.0.0.1 only (ss -ltnp 'sport = :19999'): it may answer the network without a password"
        exit 1
    fi
fi
