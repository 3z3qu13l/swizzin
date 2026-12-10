#!/bin/bash
# autobrr nginx conf
# ludviglundgren 2021 for Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
users=($(_get_user_list))

cat > /etc/nginx/apps/autobrr.conf << 'AUTOBRR'
location /autobrr/ {
    proxy_pass              http://$remote_user.autobrr;
    proxy_http_version      1.1;
    proxy_set_header        X-Forwarded-Host        $http_host;

    auth_basic "What's the password?";
    auth_basic_user_file /etc/htpasswd;

    rewrite ^/autobrr/(.*) /$1 break;
}
AUTOBRR

for user in ${users[@]}; do
    port=$(_user_conf_port "$user" "/home/${user}/.config/autobrr/config.toml" port) || {
        echo_warn "No valid autobrr port in /home/${user}/.config/autobrr/config.toml, autobrr skipped for ${user}"
        continue
    }
    cat > /etc/nginx/conf.d/${user}.autobrr.conf << AUTOBRRUC
upstream ${user}.autobrr {
  server 127.0.0.1:${port};
}
AUTOBRRUC

    # change listening addr to 127.0.0.1, and the base URL box remove nginx set to the root back to /autobrr/
    before=$(nginx_sum "$user" "/home/${user}/.config/autobrr/config.toml")
    _rewrite_file "$user" "/home/${user}/.config/autobrr/config.toml" sed -e 's|host = "0.0.0.0"|host = "127.0.0.1"|g' -e 's|^baseUrl = "/"$|baseUrl = "/autobrr/"|' ||
        echo_warn "Could not move autobrr of ${user} to 127.0.0.1, it may still answer on its own port (see $log)"

    if [[ $(nginx_sum "$user" "/home/${user}/.config/autobrr/config.toml") != "$before" ]]; then
        echo_log_only "Restarting autobrr for ${user}"
        systemctl try-restart autobrr@${user}
    fi

done
