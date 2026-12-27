#!/usr/bin/env bash
# Maintainerr listens on a socket, not a port, and has no login of its own

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/maintainerr
. /etc/swizzin/sources/functions/maintainerr

check_service "maintainerr" || BAD=true
echo_log_only "Checking if Maintainerr answers on ${maintainerr_socket}"
curl -sSf --max-time 10 --unix-socket "$maintainerr_socket" "http://localhost${maintainerr_base}/api/health/ready" -o /dev/null >> "$log" 2>&1 || {
    echo_warn "Querying ${maintainerr_base}/api/health/ready on ${maintainerr_socket} failed"
    BAD=true
}
# another local account would use it without the site password
check_socket_closed Maintainerr "$maintainerr_socket" "http://localhost${maintainerr_base}/api/health/ready" "box upgrade maintainerr" || BAD=true
# also checks the site password, the only one in front of it
check_nginx "maintainerr/" || BAD=true

evaluate_bad "maintainerr"
