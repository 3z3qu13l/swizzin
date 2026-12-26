#!/bin/bash
# autobrr nginx conf
# ludviglundgren 2021 for Swizzin

#shellcheck source=sources/functions/peruser
. /etc/swizzin/sources/functions/peruser

for user in $(_get_user_list); do
    peruser_port autobrr "$user" || continue
    # shellcheck disable=SC2154 # port is set by peruser_port
    nginx_user_upstream "$user" autobrr "$port"
    # off nginx, its base URL is the root (peruser_open_filter)
    peruser_local autobrr "$user" -e 's|^baseUrl = "/"$|baseUrl = "/autobrr/"|'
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
