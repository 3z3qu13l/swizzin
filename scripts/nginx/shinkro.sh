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
# change listening addr to 127.0.0.1
nginx_rewrite_restart "shinkro@${user}" "$user" "$conf" "Could not move shinkro to 127.0.0.1, it may still answer on its own port" \
    sed 's|Host = "0.0.0.0"|Host = "127.0.0.1"|g'

nginx_app_conf /etc/nginx/apps/shinkro.conf "shinkro" << SHINKRO || exit 1
location /shinkro/ {
    proxy_pass              http://127.0.0.1:${port};
    proxy_set_header        Host                    \$host;
    proxy_set_header        X-Forwarded-For         \$remote_addr;
    proxy_set_header        X-Forwarded-Host        \$host;
    proxy_set_header        X-Forwarded-Proto       \$scheme;
    proxy_set_header        Upgrade                 \$http_upgrade;
    proxy_set_header        Connection              \$http_connection;

    auth_basic "What's the password?";
    auth_basic_user_file /etc/htpasswd.d/htpasswd.${user};
    proxy_set_header Authorization "";
}
SHINKRO
