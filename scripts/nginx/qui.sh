#!/bin/bash
# qui nginx conf
# soup 2025 for Swizzin

#shellcheck source=sources/functions/peruser
. /etc/swizzin/sources/functions/peruser

for user in $(_get_user_list); do
    peruser_port qui "$user" || continue
    # shellcheck disable=SC2154 # port is set by peruser_port
    nginx_user_upstream "$user" qui "$port"
    peruser_local qui "$user"
done

{
    nginx_bare_redirect qui
    cat << 'qui'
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
    proxy_set_header Authorization "";
}
qui
} | nginx_app_conf /etc/nginx/apps/qui.conf "qui" || exit 1
