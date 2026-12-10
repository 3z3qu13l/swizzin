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
    atleastonerunning=true

    check_enabled_service "wg-quick@$iface" || BAD=true

    wg show "$iface" >> "$log" 2>&1 || {
        BAD=true
        echo_warn "wg Interface for $user is down"
    }

done

if [[ "$atleastonerunning" = "true" ]]; then
    #Check nginx only once beause if the config works for one, it will work for all
    evaluate_bad "wireguard"
else
    echo_warn "No wireguard instance was running"
fi
