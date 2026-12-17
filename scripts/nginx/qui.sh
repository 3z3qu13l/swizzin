#!/bin/bash
# qui nginx conf
# soup 2025 for Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
mapfile -t users < <(_get_user_list)

nginx_app_conf /etc/nginx/apps/qui.conf "qui" << 'qui' || exit 1
# Redirect /qui to /qui/ for proper SPA routing
location = /qui {
    return 301 /qui/;
}

location /qui/ {
    proxy_pass              http://$remote_user.qui;
    proxy_http_version      1.1;
    proxy_set_header        Host $host;
    proxy_set_header        X-Real-IP $remote_addr;
    proxy_set_header        X-Forwarded-For $remote_addr;
    proxy_set_header        X-Forwarded-Proto $scheme;
    proxy_set_header        X-Forwarded-Host $http_host;

    auth_basic "What's the password?";
    auth_basic_user_file /etc/htpasswd;
}
qui

for user in "${users[@]}"; do
    port=$(_user_conf_port "$user" "/home/${user}/.config/qui/config.toml" port) || {
        echo_warn "No valid qui port in /home/${user}/.config/qui/config.toml, qui skipped for ${user}"
        continue
    }
    cat > "/etc/nginx/conf.d/${user}.qui.conf" << quiUC
upstream ${user}.qui {
  server 127.0.0.1:${port};
}
quiUC

    # change listening addr to 127.0.0.1
    nginx_rewrite_restart "qui@${user}" "$user" "/home/${user}/.config/qui/config.toml" "Could not move qui of ${user} to 127.0.0.1, it may still answer on its own port" \
        sed 's|host = "0.0.0.0"|host = "127.0.0.1"|g'

done
