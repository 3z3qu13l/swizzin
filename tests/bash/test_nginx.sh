#!/bin/bash
# sources/functions/nginx: what the apps' nginx scripts print and set up
# shellcheck disable=SC2016,SC2329 # nginx's variables and commands for eval, as text; the commands it stands in for are
# called by the functions tested

# shellcheck source=tests/bash/lib.sh
. /etc/swizzin/tests/bash/lib.sh
# shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx

location=$(nginx_app_location app http://127.0.0.1:8081/app/)
check "the site password, the master's" 1 "$(grep -c 'auth_basic_user_file /etc/htpasswd.d/htpasswd.master1;' <<<"$location")"
check "kept from the app" 1 "$(grep -c 'proxy_set_header Authorization "";' <<<"$location")"
check "the bare path goes to the slash, without a login" 1 "$(grep -c 'return 301 /app/' <<<"$location")"
check "passed on when the app checks it" 0 "$(nginx_app_location app http://127.0.0.1:8081/app/ pass-login | grep -c Authorization)"

site=/etc/nginx/sites-enabled/default
rm -f "$site"
check "no main site" _ "$(nginx_main_host)"
printf 'server {\n  server_name _;\n}\n' >"$site"
check "a main site without a name" _ "$(nginx_main_host)"
printf 'server {\n  server_name example.com;\n  return 301 https://$host;\n}\nserver {\n  server_name other;\n}\n' >"$site"
check "the first name" example.com "$(nginx_main_host)"

nginx_http2_directive() { true; }
conf=/etc/nginx/sites-enabled/app
check_rc "a main site without a certificate ends the script" 1 eval '(nginx_own_head app App "$conf" 5000; exit 0)'
printf '  ssl_certificate /etc/ssl/a.pem;\n  ssl_certificate_key /etc/ssl/a.key;\n' >>"$site"
check_rc "an app without its port too" 1 eval '(nginx_own_head app App "$conf" ""; exit 0)'
echo "  listen 10500 ssl;" >"$conf"
nginx_own_head app App "$conf" 5000
# shellcheck disable=SC2154 # set by nginx_own_head
check "the port it already has" "listen 10500 ssl;" "$(sed -n '1s/^ *//p' <<<"$head")"

systemctl() { :; }
rm -f /install/.nginx.lock
check_rc "without nginx, nothing to set up" 1 nginx_app_setup none None
touch /install/.nginx.lock
check_rc "a conf nginx refuses ends the install" 1 eval '(nginx_app_setup none None; exit 0)'

nginx_proxy_app_snippet
check "the proxy snippet" 1 "$(grep -c 'proxy_set_header Host $http_host;' /etc/nginx/snippets/proxy-app.conf)"

exit "$fails"
