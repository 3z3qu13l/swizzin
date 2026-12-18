#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/flood
. /etc/swizzin/sources/functions/flood

readarray -t users < <(_get_user_list)
for user in "${users[@]}"; do
    set_up_for Flood "$user" "$(flood_port_conf "$user")" || continue
    check_service "flood@$user" || BAD=true
    port=$(flood_port "$user") || {
        echo_warn "No valid FLOOD_PORT for $user"
        BAD=true
        continue
    }
    check_port "$port" || {
        BAD=true
        continue
    }
    check_local_guard "The Flood of $user" "$port" || BAD=true
    check_own_login "The Flood of $user" login_json "$(flood_auth_url "$user")/authenticate" "$user" || BAD=true
    # without its cookie, verify answers 401; 200 with --auth=none, or while the account is not made yet
    check_login_asked "The Flood of $user" "$(flood_auth_url "$user")/verify" || BAD=true
    flood_accounts "$user" | check_accounts "The Flood of $user" "$user" || BAD=true
done
# nginx serves Flood's page to anyone, and asks the site password for its API
check_nginx --open "flood" || BAD=true
check_nginx_auth "flood/api/" || BAD=true

evaluate_bad "flood"
