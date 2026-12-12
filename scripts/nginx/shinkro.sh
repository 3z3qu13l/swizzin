#!/bin/bash
# shinkro nginx conf
# 2025 for Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
user=$(_get_master_username)
conf="/home/${user}/.config/shinkro/config.toml"

port=$(_user_conf_port "$user" "$conf" Port) || {
    echo_error "No valid shinkro port in ${conf}"
    exit 1
}
cat > /etc/nginx/apps/shinkro.conf << SHINKRO
location /shinkro/ {
    proxy_pass              http://127.0.0.1:${port};
    proxy_set_header        Host                    \$host;
    proxy_set_header        X-Forwarded-For         \$proxy_add_x_forwarded_for;
    proxy_set_header        X-Forwarded-Host        \$host;
    proxy_set_header        X-Forwarded-Proto       \$scheme;
    proxy_set_header        Upgrade                 \$http_upgrade;
    proxy_set_header        Connection              \$http_connection;

    auth_basic "What's the password?";
    auth_basic_user_file /etc/htpasswd.d/htpasswd.${user};
}
SHINKRO

# change listening addr to 127.0.0.1
before=$(nginx_sum "$user" "$conf")
_rewrite_file "$user" "$conf" sed 's|Host = "0.0.0.0"|Host = "127.0.0.1"|g' ||
    echo_warn "Could not move shinkro to 127.0.0.1, it may still answer on its own port (see $log)"

if [[ $(nginx_sum "$user" "$conf") != "$before" ]]; then
    echo_log_only "Restarting shinkro"
    systemctl try-restart "shinkro@${user}"
fi
