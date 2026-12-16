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
# it has no login: another local account, even one in the www-data group as older installs made them, must not open
# its socket, nor find it on its old port
for group in nogroup www-data; do
    if (cd / && runuser -u nobody -g "$group" -- curl -s --max-time 10 --unix-socket "$netdata_socket" http://localhost/api/v1/info -o /dev/null); then
        echo_warn "An account of group $group can open Netdata's socket ${netdata_socket}: check the mode and ACL of ${netdata_socket%/*}"
        BAD=true
    fi
done
if [[ -n $(ss -Hltn 'sport = :19999') ]]; then
    echo_warn "Netdata listens on port 19999, open to every local account: run bash /etc/swizzin/scripts/nginx/netdata.sh"
    BAD=true
fi
# also checks the master's site password, the only one in front of it
check_nginx "netdata/" || BAD=true

evaluate_bad "netdata"
