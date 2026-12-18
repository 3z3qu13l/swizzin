#!/bin/bash
# netronome nginx conf
# soup 2025 for Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
user=$(_get_master_username)
conf="/home/${user}/.config/netronome/config.toml"

port=$(_user_conf_port "$user" "$conf" port) || {
    echo_error "No valid netronome port in ${conf}"
    exit 1
}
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

# change listening addr to 127.0.0.1
nginx_rewrite_restart "netronome@${user}" "$user" "$conf" "Could not move netronome to 127.0.0.1, it may still answer on its own port" \
    sed 's|host = "0.0.0.0"|host = "127.0.0.1"|g'
