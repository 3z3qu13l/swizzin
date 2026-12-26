#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

check_service "syncthing@$(_get_master_username)" || BAD=true
check_port_curl "8384" || BAD=true
check_login_guard "Syncthing" 8384 || BAD=true
# its API refuses a request without the login, as one from another local account would be. With the CSRF token its
# page hands out, or the API answers 403 with no login set too
jar=$(mktemp)
curl -s --connect-timeout 10 --max-time 30 -o /dev/null -c "$jar" http://127.0.0.1:8384/
csrf=$(awk '$6 ~ /^CSRF-Token-/ { print "X-" $6 ": " $7; exit }' "$jar")
code="no CSRF token"
[[ -n $csrf ]] && code=$(curl -s --connect-timeout 10 --max-time 30 -o /dev/null -w '%{http_code}' -b "$jar" -H "$csrf" http://127.0.0.1:8384/rest/system/status)
rm -f "$jar"
if [[ $code != 403 ]]; then
    echo_warn "Syncthing answered ${code} without a login, 403 expected"
    BAD=true
fi
check_nginx "syncthing/" || BAD=true

evaluate_bad "syncthing"
