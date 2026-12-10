#!/bin/bash
# qui nginx conf
# soup 2025 for Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
users=($(_get_user_list))

cat > /etc/nginx/apps/qui.conf << 'qui'
# Redirect /qui to /qui/ for proper SPA routing
location = /qui {
    return 301 /qui/;
}

location /qui/ {
    proxy_pass              http://$remote_user.qui;
    proxy_http_version      1.1;
    proxy_set_header        Host $host;
    proxy_set_header        X-Real-IP $remote_addr;
    proxy_set_header        X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header        X-Forwarded-Proto $scheme;
    proxy_set_header        X-Forwarded-Host $http_host;

    auth_basic "What's the password?";
    auth_basic_user_file /etc/htpasswd;
}
qui

for user in ${users[@]}; do
    port=$(_user_conf_port "$user" "/home/${user}/.config/qui/config.toml" port) || {
        echo_warn "No valid qui port in /home/${user}/.config/qui/config.toml, qui skipped for ${user}"
        continue
    }
    cat > /etc/nginx/conf.d/${user}.qui.conf << quiUC
upstream ${user}.qui {
  server 127.0.0.1:${port};
}
quiUC

    # change listening addr to 127.0.0.1
    before=$(nginx_sum "$user" "/home/${user}/.config/qui/config.toml")
    _rewrite_file "$user" "/home/${user}/.config/qui/config.toml" sed 's|host = "0.0.0.0"|host = "127.0.0.1"|g' ||
        echo_warn "Could not move qui of ${user} to 127.0.0.1, it may still answer on its own port (see $log)"

    if [[ $(nginx_sum "$user" "/home/${user}/.config/qui/config.toml") != "$before" ]]; then
        echo_log_only "Restarting qui for ${user}"
        systemctl try-restart qui@${user}
    fi

done
