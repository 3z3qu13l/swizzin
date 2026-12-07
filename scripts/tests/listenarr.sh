#!/usr/bin/env bash
# Listenarr has its own nginx server block, not a /listenarr location

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/listenarr
. /etc/swizzin/sources/functions/listenarr

check_service "listenarr" || BAD=true
check_port_curl "$(listenarr_port)" || BAD=true
# Listenarr turns its login off when its config.json is missing or damaged, or from its settings
echo_log_only "Checking that Listenarr's login is on"
curl -sS "http://127.0.0.1:$(listenarr_port)/api/v1/configuration/bootstrap" 2>> "$log" | grep -q '"authenticationRequired":true' || {
    echo_warn "Listenarr's login is off: turn it back on in its settings, or set \"AuthenticationRequired\": \"true\" in $(_listenarr_datadir)/config/config.json and restart it"
    BAD=true
}
if [[ -f /install/.nginx.lock ]]; then
    echo_log_only "Checking if listenarr is reachable via nginx"
    master=$(_get_master_username)
    password=$(_get_user_password "$master")
    password=${password//\\/\\\\}
    # the site password goes to curl on stdin, out of the process list
    curl -sSfk -K - "https://127.0.0.1:$(listenarr_nginx_port)/" -o /dev/null >> "$log" 2>&1 <<< "user = \"${master}:${password//\"/\\\"}\"" || {
        echo_warn "Querying https://127.0.0.1:$(listenarr_nginx_port)/ failed"
        BAD=true
    }
fi

evaluate_bad "listenarr"
