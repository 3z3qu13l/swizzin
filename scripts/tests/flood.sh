#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/flood
. /etc/swizzin/sources/functions/flood

readarray -t users < <(_get_user_list)
for user in "${users[@]}"; do
    systemctl -q is-enabled "flood@$user" 2> /dev/null || {
        echo_log_only "flood@$user is not enabled, skipping"
        continue
    }
    check_service "flood@$user" || BAD=true
    port=$(flood_port "$user") || {
        echo_warn "No valid FLOOD_PORT for $user"
        BAD=true
        continue
    }
    check_port "$port" || BAD=true
done
check_nginx "flood" || BAD=true

evaluate_bad "flood"
