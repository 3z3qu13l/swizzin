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
fi

evaluate_bad "superstation"
