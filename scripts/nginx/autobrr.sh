#!/bin/bash
# autobrr nginx conf
# ludviglundgren 2021 for Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
mapfile -t users < <(_get_user_list)

for user in "${users[@]}"; do
    port=$(_user_conf_port "$user" "/home/${user}/.config/autobrr/config.toml" port) || {
        echo_warn "No valid autobrr port in /home/${user}/.config/autobrr/config.toml, autobrr skipped for ${user}"
        continue
    }
    cat > "$(_user_nginx_conf "$user" autobrr)" << AUTOBRRUC
upstream ${user}.autobrr {
  server 127.0.0.1:${port};
}
AUTOBRRUC

    # change listening addr to 127.0.0.1, and the base URL box remove nginx set to the root back to /autobrr/
    nginx_rewrite_restart "autobrr@${user}" "$user" "/home/${user}/.config/autobrr/config.toml" "Could not move autobrr of ${user} to 127.0.0.1, it may still answer on its own port" \
        sed -e 's|host = "0.0.0.0"|host = "127.0.0.1"|g' -e 's|^baseUrl = "/"$|baseUrl = "/autobrr/"|'

done

nginx_app_conf /etc/nginx/apps/autobrr.conf "autobrr" << 'AUTOBRR' || exit 1
location /autobrr/ {
    proxy_pass              http://$remote_user.autobrr;
    proxy_http_version      1.1;
    proxy_set_header        X-Forwarded-Host        $http_host;
    proxy_set_header        X-Forwarded-For         $remote_addr;

    auth_basic "What's the password?";
    auth_basic_user_file /etc/htpasswd;
    proxy_set_header Authorization "";

    rewrite ^/autobrr/(.*) /$1 break;
}
AUTOBRR
