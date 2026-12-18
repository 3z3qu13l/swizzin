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
    check_own_login "The Flood of $user" login_json "$(flood_auth_url "$user")/authenticate" "$user" || BAD=true
    # without its cookie, verify answers 401; 200 with --auth=none, or while the account is not made yet
    check_login_asked "The Flood of $user" "$(flood_auth_url "$user")/verify" || BAD=true
    # NeDB appends each change: the last copy of each record counts, and a deleted record drops out
    # shellcheck disable=SC2016 # the $ are jq's
    _as_user "$user" jq -rs 'reduce (.[] | select(._id)) as $d ({}; if $d["$$deleted"] then del(.[$d._id]) else .[$d._id] = $d end) | .[].username // empty' \
        "/home/$user/.config/flood/db/users.db" 2> /dev/null | check_accounts "The Flood of $user" "$user" || BAD=true
done
# nginx serves Flood's page to anyone, and asks the site password for its API
check_nginx --open "flood" || BAD=true
check_nginx_auth "flood/api/" || BAD=true

evaluate_bad "flood"
