#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

# The web root is /sickgear: the port answers 404 on /, so only check it is open.
check_service "sickgear" || BAD=true
check_port "sickgear" || BAD=true
check_login_guard "SickGear" 8081 || BAD=true
# its own login (the master's, set by the install), asked on its own port too
check_sickbeard_login sickgear || BAD=true
# Its login page answers 401, which check_nginx (curl -f, following redirects) takes for a failure: through nginx, with
# the site password, /sickgear/ must answer without following its redirect to that page. nginx alone would answer 401
if [[ -f /install/.nginx.lock ]]; then
    code=$(_curl_user_config "$(_get_master_username)" | curl -K - -sk --connect-timeout 10 --max-time 30 -o /dev/null -w '%{http_code}' https://127.0.0.1/sickgear/)
    if [[ ! $code =~ ^[23] ]]; then
        echo_warn "Querying https://127.0.0.1/sickgear/ answered $code"
        BAD=true
    fi
    check_nginx_auth "sickgear/" || BAD=true
else
    echo_warn "nginx not installed, cannot verify if sickgear is reachable through it. Skipping."
fi

evaluate_bad "sickgear"
