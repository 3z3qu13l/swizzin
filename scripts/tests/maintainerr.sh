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
check_nginx "maintainerr/" || BAD=true
# the site password is the only one in front of it
if [[ -f /install/.nginx.lock ]]; then
    code=$(curl -sk --connect-timeout 10 --max-time 30 -o /dev/null -w '%{http_code}' "https://127.0.0.1${maintainerr_base}/api/settings")
    if [[ $code != 401 ]]; then
        echo_warn "nginx answered ${code} without the site password on ${maintainerr_base}/api/settings, 401 expected: Maintainerr has no login of its own"
        BAD=true
    fi
fi

evaluate_bad "maintainerr"
