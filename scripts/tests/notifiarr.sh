#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/notifiarr
. /etc/swizzin/sources/functions/notifiarr

check_service "notifiarr" || BAD=true
echo_log_only "Checking if notifiarr answers on its port"
curl -sSf --connect-timeout 10 --max-time 30 "http://127.0.0.1:$(notifiarr_port)/notifiarr/" -o /dev/null >> "$log" 2>&1 || {
    echo_warn "Querying http://127.0.0.1:$(notifiarr_port)/notifiarr/ failed"
    BAD=true
}
check_login_guard "Notifiarr" "$(notifiarr_port)" || BAD=true
check_nginx "notifiarr/" || BAD=true

evaluate_bad "notifiarr"
