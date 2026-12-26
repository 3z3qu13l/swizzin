#!/bin/bash
# netronome nginx conf
# soup 2025 for Swizzin

#shellcheck source=sources/functions/peruser
. /etc/swizzin/sources/functions/peruser
user=$(_get_master_username)
peruser_port netronome "$user" || exit 1
peruser_local netronome "$user"

# shellcheck disable=SC2154 # port is set by peruser_port
nginx_app_conf /etc/nginx/apps/netronome.conf "netronome" << NETRONOME || exit 1
location /netronome/ {
    proxy_pass              http://127.0.0.1:${port};
    proxy_http_version      1.1;
    proxy_set_header        X-Forwarded-Host        \$http_host;
    proxy_set_header        X-Forwarded-For         \$remote_addr;

    auth_basic "What's the password?";
    auth_basic_user_file /etc/htpasswd.d/htpasswd.${user};
    proxy_set_header Authorization "";
}
NETRONOME
