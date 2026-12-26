#!/usr/bin/env bash
# Uptime Kuma has its own nginx server block, not a /uptimekuma location

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/uptimekuma
. /etc/swizzin/sources/functions/uptimekuma

check_service "uptimekuma" || BAD=true
check_port_curl "$(uptimekuma_port)" || BAD=true
# its metrics open without a login once "Disable Auth" is ticked in its settings
check_login_asked "Uptime Kuma" "http://127.0.0.1:$(uptimekuma_port)/metrics" || BAD=true
if [[ -f /install/.nginx.lock ]]; then
    echo_log_only "Checking if uptimekuma is reachable via nginx"
    curl -sSfk --connect-timeout 10 --max-time 30 "https://127.0.0.1:$(nginx_conf_port "$uptimekuma_nginx_conf")/" -o /dev/null >> "$log" 2>&1 || {
        echo_warn "Querying https://127.0.0.1:$(nginx_conf_port "$uptimekuma_nginx_conf")/ failed"
        BAD=true
    }
fi

[[ ! -f /install/.nginx.lock ]] || check_login_limit -H $'Authorization:\tBasic eDp4' "Uptime Kuma" ":$(nginx_conf_port "$uptimekuma_nginx_conf")/metrics" || BAD=true

evaluate_bad "uptimekuma"
