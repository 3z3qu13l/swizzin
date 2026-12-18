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
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

user=$(_get_master_username)
isactive=$(systemctl is-active netdata)

# Netdata has no login: behind nginx it only answers on its socket, which other local accounts cannot open, and
# nginx lets in the master only. Netdata 2.x ships no netdata.conf: it runs on built-in defaults and reads only the
# settings a netdata.conf overrides
if ! conf=$(netdata_conf); then
    echo_error "Netdata's configuration directory was not found"
    exit 1
fi
if ! netdata_socket_dir; then
    echo_error "Could not create ${netdata_socket%/*} for Netdata's socket"
    exit 1
fi
bind=$(netdata_web_bind "$conf")
if [[ $bind != "unix:${netdata_socket}" ]]; then
    [[ -n $bind && $bind != 127.0.0.1 ]] && echo_warn "Netdata's [web] bind to was \"$bind\" in $conf, now unix:${netdata_socket}"
    if ! netdata_web_bind_set "$conf" "unix:${netdata_socket}" || [[ $(netdata_web_bind "$conf") != "unix:${netdata_socket}" ]]; then
        echo_error "Could not write \"bind to = unix:${netdata_socket}\" in [web] of $conf"
        exit 1
    fi
    [[ $isactive == "active" ]] && systemctl restart netdata
fi

nginx_app_conf /etc/nginx/apps/netdata.conf "Netdata" << NET || exit 1
$(nginx_bare_redirect netdata)

location ~ ^/netdata/(?<ndpath>.*) {
  proxy_redirect off;
  proxy_set_header Host \$host;

  proxy_set_header X-Forwarded-Host \$host;
  proxy_set_header X-Forwarded-Server \$host;
  proxy_set_header X-Forwarded-For \$remote_addr;
  proxy_http_version 1.1;
  proxy_pass_request_headers on;
  proxy_set_header Connection "keep-alive";
  proxy_store off;
  proxy_pass http://unix:${netdata_socket}:/\$ndpath\$is_args\$args;
  auth_basic "What's the password?";
  auth_basic_user_file /etc/htpasswd.d/htpasswd.${user};
  proxy_set_header Authorization "";

  gzip on;
  gzip_proxied any;
  gzip_types *;
}
NET
nginx_reload

if [[ $isactive == "active" ]]; then
    # two config directories, or a setting netdata ignores, would leave it on its port, open to every local account
    if ! netdata_listens_socket; then
        echo_error "Netdata does not answer on ${netdata_socket} only (ss -ltnp 'sport = :19999'): other local accounts may reach it without a password"
        exit 1
    fi
fi
