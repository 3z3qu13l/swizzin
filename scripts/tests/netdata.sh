#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/netdata
. /etc/swizzin/sources/functions/netdata

check_service "netdata" || BAD=true
echo_log_only "Checking if Netdata answers on ${netdata_socket}"
_retry_fresh curl -sSf --max-time 10 --unix-socket "$netdata_socket" http://localhost/api/v1/info -o /dev/null >> "$log" 2>&1 || {
    echo_warn "Querying /api/v1/info on ${netdata_socket} failed"
    BAD=true
}
# it has no login: another local account must not open its socket, nor find it on its old port
check_socket_closed Netdata "$netdata_socket" http://localhost/api/v1/info "bash /etc/swizzin/scripts/nginx/netdata.sh" || BAD=true
if [[ -n $(ss -Hltn 'sport = :19999') ]]; then
    echo_warn "Netdata listens on port 19999, open to every local account: run bash /etc/swizzin/scripts/nginx/netdata.sh"
    BAD=true
fi
# also checks the master's site password, the only one in front of it
check_nginx "netdata/" || BAD=true

evaluate_bad "netdata"
