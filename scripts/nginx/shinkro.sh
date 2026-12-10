#!/bin/bash
# shinkro nginx conf
# 2025 for Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
readarray -t users < <(_get_user_list)

cat > /etc/nginx/apps/shinkro.conf << 'SHINKRO'
location /shinkro/ {
    proxy_pass              http://$remote_user.shinkro;
    proxy_set_header        Host                    $host;
    proxy_set_header        X-Forwarded-For         $proxy_add_x_forwarded_for;
    proxy_set_header        X-Forwarded-Host        $host;
    proxy_set_header        X-Forwarded-Proto       $scheme;
    proxy_set_header        Upgrade                 $http_upgrade;
    proxy_set_header        Connection              $http_connection;

    auth_basic "What's the password?";
    auth_basic_user_file /etc/htpasswd;
}
SHINKRO

for user in "${users[@]}"; do
    port=$(_user_conf_port "$user" "/home/${user}/.config/shinkro/config.toml" Port) || {
        echo_warn "No valid shinkro port in /home/${user}/.config/shinkro/config.toml, shinkro skipped for ${user}"
        continue
    }
    cat > "/etc/nginx/conf.d/${user}.shinkro.conf" << SHINKROUC
upstream ${user}.shinkro {
  server 127.0.0.1:${port};
}
SHINKROUC

    # change listening addr to 127.0.0.1
    before=$(nginx_sum "$user" "/home/${user}/.config/shinkro/config.toml")
    _rewrite_file "$user" "/home/${user}/.config/shinkro/config.toml" sed 's|Host = "0.0.0.0"|Host = "127.0.0.1"|g' ||
        echo_warn "Could not move shinkro of ${user} to 127.0.0.1, it may still answer on its own port (see $log)"

    if [[ $(nginx_sum "$user" "/home/${user}/.config/shinkro/config.toml") != "$before" ]]; then
        echo_log_only "Restarting shinkro for ${user}"
        systemctl try-restart "shinkro@${user}"
    fi

done
