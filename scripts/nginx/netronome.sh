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
cat > /etc/nginx/apps/netronome.conf << NETRONOME
location /netronome/ {
    proxy_pass              http://127.0.0.1:${port};
    proxy_http_version      1.1;
    proxy_set_header        X-Forwarded-Host        \$http_host;

    auth_basic "What's the password?";
    auth_basic_user_file /etc/htpasswd.d/htpasswd.${user};
}
NETRONOME

# change listening addr to 127.0.0.1
before=$(nginx_sum "$user" "$conf")
_rewrite_file "$user" "$conf" sed 's|host = "0.0.0.0"|host = "127.0.0.1"|g' ||
    echo_warn "Could not move netronome to 127.0.0.1, it may still answer on its own port (see $log)"

if [[ $(nginx_sum "$user" "$conf") != "$before" ]]; then
    echo_log_only "Restarting netronome"
    systemctl try-restart "netronome@${user}"
fi
