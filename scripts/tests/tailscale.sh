#!/usr/bin/env bash
# Tailscale tests: no port or page of its own, the node must be logged in to the tailnet and up

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

if check_service "tailscaled"; then
    # exits non-zero when logged out or stopped (tailscale down)
    tailscale status >> "$log" 2>&1 || {
        echo_warn "Tailscale is logged out or down, see tailscale status"
        BAD=true
    }
else
    BAD=true
fi

evaluate_bad "tailscale"
