#!/usr/bin/env bash
# Decluttarr tests: no port or page of its own, its service, which keeps running

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/decluttarr
. /etc/swizzin/sources/functions/decluttarr

# active most of the time in a restart loop too
if ! check_service "decluttarr"; then
    BAD=true
elif ! _decluttarr_runs; then
    echo_warn "Decluttarr stops and starts again without working: the *arr apps refuse the address or API key in its config.yaml, or it is not valid (journalctl -u decluttarr)"
    BAD=true
fi

evaluate_bad "decluttarr"
