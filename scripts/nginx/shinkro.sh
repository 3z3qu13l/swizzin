#!/bin/bash
# shinkro nginx conf
# 2025 for Swizzin

#shellcheck source=sources/functions/peruser
. /etc/swizzin/sources/functions/peruser
user=$(_get_master_username)
peruser_port shinkro "$user" || exit 1
peruser_local shinkro "$user"

# shellcheck disable=SC2154 # port is set by peruser_port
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
