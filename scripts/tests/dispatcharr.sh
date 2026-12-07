#!/usr/bin/env bash
# Dispatcharr has its own nginx server block, not a /dispatcharr location, and its own Redis

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/dispatcharr
. /etc/swizzin/sources/functions/dispatcharr

check_service "dispatcharr-redis" || BAD=true
check_service "dispatcharr" || BAD=true
check_port_curl "$(dispatcharr_port)" || BAD=true
echo_log_only "Checking if dispatcharr is reachable via nginx"
curl -sSfk "https://127.0.0.1:$(dispatcharr_nginx_port)/" -o /dev/null >> "$log" 2>&1 || {
    echo_warn "Querying https://127.0.0.1:$(dispatcharr_nginx_port)/ failed"
    BAD=true
}

evaluate_bad "dispatcharr"
