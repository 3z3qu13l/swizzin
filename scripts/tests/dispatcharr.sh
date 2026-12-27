#!/usr/bin/env bash
# Dispatcharr has its own nginx server block, not a /dispatcharr location, and its own Redis

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/dispatcharr
. /etc/swizzin/sources/functions/dispatcharr

check_service "dispatcharr-redis" || BAD=true
check_service "dispatcharr" || BAD=true
check_port_curl "$(dispatcharr_port)" || BAD=true
check_login_asked "Dispatcharr" "http://127.0.0.1:$(dispatcharr_port)/api/channels/channels/" || BAD=true
# no login on it: closed to every address, 127.0.0.1 included, unless the admin opened it in Network Access
check_login_asked "Dispatcharr's M3U link" "http://127.0.0.1:$(dispatcharr_port)/output/m3u" 403 || BAD=true
require_nginx Dispatcharr || BAD=true
check_nginx_port --open Dispatcharr dispatcharr "$dispatcharr_nginx_conf" || BAD=true
if [[ -f $dispatcharr_nginx_conf ]]; then
    # its limit on tries counts the address nginx sends, which another account could make up on its ports
    check_login_guard "Dispatcharr" "$(dispatcharr_port)" "$(_dispatcharr_env DISPATCHARR_WS_PORT)" || BAD=true
    check_login_guard "Dispatcharr's Redis" "$(_dispatcharr_env REDIS_PORT)" || BAD=true
    # without their trailing slash: with it, Dispatcharr would count these as failed logins, and tell the admin
    check_login_limit "Dispatcharr" ":$(nginx_conf_port "$dispatcharr_nginx_conf")/api/accounts/"{token,auth/login} || BAD=true
fi

evaluate_bad "dispatcharr"
