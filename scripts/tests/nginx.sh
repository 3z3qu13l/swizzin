#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

echo_log_only "Checking nginx config"
nginx -t > /dev/null 2>&1 || {
    nginx -t
    echo_warn "nginx config is invalid"
    BAD="true"
}

check_service "nginx" || BAD="true"
check_port "443" || BAD="true"

# the API keys that clients put in an address stay out of its log, but in a format of the admin's own
grep -qE '^\s*access_log\s+/var/log/nginx/access\.log;' /etc/nginx/nginx.conf && own_format= || own_format=1
mark=swizzin-test-$(openssl rand -hex 8)
for url in http://127.0.0.1/ https://127.0.0.1/; do
    curl -sk --connect-timeout 10 --max-time 30 -o /dev/null "${url}swizzin-test?apikey=${mark}"
done
# nginx writes a line once the request is over
sleep 1
if [[ -z $own_format ]] && grep -qsF -- "$mark" /var/log/nginx/access.log; then
    echo_warn "nginx's access.log keeps the API keys that clients put in an address: run box upgrade nginx"
    BAD="true"
fi

check_f2b_jails sshd nginx-http-auth swizzin-refused || BAD="true"

evaluate_bad "nginx"
