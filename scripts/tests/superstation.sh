#!/usr/bin/env bash
# Superstation has its own nginx server block, not a /superstation location

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/superstation
. /etc/swizzin/sources/functions/superstation

check_service "superstation" || BAD=true
check_port_curl "$(superstation_port)" || BAD=true
check_login_asked "Superstation" "http://127.0.0.1:$(superstation_port)/api/config" || BAD=true
if [[ -f /install/.nginx.lock ]]; then
    echo_log_only "Checking if superstation is reachable via nginx"
    curl -sSfk --connect-timeout 10 --max-time 30 "https://127.0.0.1:$(nginx_conf_port "$superstation_nginx_conf")/" -o /dev/null >> "$log" 2>&1 || {
        echo_warn "Querying https://127.0.0.1:$(nginx_conf_port "$superstation_nginx_conf")/ failed"
        BAD=true
    }
    check_login_limit "Superstation" ":$(nginx_conf_port "$superstation_nginx_conf")/api/login" || BAD=true
    # its limit on tries counts the address nginx sends, which another account could make up on its port
    check_login_guard "Superstation" "$(superstation_port)" || BAD=true
    if [[ $(curl -sk --path-as-is --connect-timeout 10 --max-time 30 -o /dev/null -w '%{http_code}' "https://127.0.0.1:$(nginx_conf_port "$superstation_nginx_conf")//x/api/login") != 400 ]]; then
        echo_warn "nginx passes on Superstation's login written as //x/api/login, which it does not limit: run box upgrade nginx"
        BAD=true
    fi
fi

evaluate_bad "superstation"
