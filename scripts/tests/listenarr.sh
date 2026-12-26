#!/usr/bin/env bash
# Listenarr has its own nginx server block, not a /listenarr location

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/listenarr
. /etc/swizzin/sources/functions/listenarr

check_service "listenarr" || BAD=true
# Listenarr turns its login off when its config.json is missing or damaged, or from its settings. Only asked once it
# answers: stopped, it would be reported as off too
if check_port_curl "$(listenarr_port)"; then
    echo_log_only "Checking that Listenarr's login is on"
    curl -sS --connect-timeout 10 --max-time 30 "http://127.0.0.1:$(listenarr_port)/api/v1/configuration/bootstrap" 2>> "$log" | grep -q '"authenticationRequired":true' || {
        echo_warn "Listenarr's login is off: turn it back on in its settings, or set \"AuthenticationRequired\": \"true\" in $(_listenarr_datadir)/config/config.json and restart it"
        BAD=true
    }
    check_login_guard "Listenarr" "$(listenarr_port)" || BAD=true
else
    BAD=true
fi
if [[ -f /install/.nginx.lock ]]; then
    echo_log_only "Checking if listenarr is reachable via nginx"
    _curl_user_config "$(_get_master_username)" | curl -sSfk --connect-timeout 10 --max-time 30 -K - "https://127.0.0.1:$(nginx_conf_port "$listenarr_nginx_conf")/" -o /dev/null >> "$log" 2>&1 || {
        echo_warn "Querying https://127.0.0.1:$(nginx_conf_port "$listenarr_nginx_conf")/ failed"
        BAD=true
    }
    check_nginx_auth "https://127.0.0.1:$(nginx_conf_port "$listenarr_nginx_conf")/" || BAD=true
fi

evaluate_bad "listenarr"
