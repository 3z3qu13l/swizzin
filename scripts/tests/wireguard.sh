#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

readarray -t users < <(_get_user_list)
for user in "${users[@]}"; do
    iface="wg$(id -u "$user")"
    [[ -f /etc/wireguard/$iface.conf ]] || {
        echo_log_only "WireGuard is not set up for $user, skipping"
        continue
    }
    checked=true

    check_service "wg-quick@$iface" || BAD=true

    wg show "$iface" >> "$log" 2>&1 || {
        BAD=true
        echo_warn "wg Interface for $user is down"
    }

done

# not the master's tunnel: the install succeeds once any user's tunnel starts
if [[ -z $checked ]]; then
    echo_warn "WireGuard is installed but no user has a tunnel (/etc/wireguard/wg<uid>.conf): give one to a user, in a root shell, with . /etc/swizzin/sources/globals.sh && bash /usr/local/bin/swizzin/install/wireguard.sh <user>"
    BAD=true
fi

evaluate_bad "wireguard"
