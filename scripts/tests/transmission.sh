#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

readarray -t users < <(_get_user_list)
for user in "${users[@]}"; do
    set_up_for Transmission "$user" "/home/$user/.config/transmission-daemon/settings.json" || continue

    atleastonerunning=true

    check_enabled_service "transmission@$user" || {
        BAD=true
        continue
    }

    port=$(_as_user "$user" jq -r '.["rpc-port"] // empty' "/home/$user/.config/transmission-daemon/settings.json" 2> /dev/null)
    _valid_port "$port" || {
        echo_warn "No valid Transmission rpc-port for $user"
        BAD=true
        continue
    }
    _curl_user_config "$user" | check_port_curl "$port" "-K -" || BAD=true
    # its RPC refuses a request without this user's own login: no login, or another user's (local accounts reach the port)
    rpc="http://127.0.0.1:${port}/transmission/rpc"
    check_login_asked "The Transmission of $user" "$rpc" || BAD=true
    for other in "${users[@]}"; do
        [[ $other == "$user" ]] && continue
        check_login_asked "The Transmission of $user" "$rpc" "$other" || BAD=true
        break
    done
done

if [[ "$atleastonerunning" = "true" ]]; then
    #Check nginx only once beause if the config works for one, it will work for all
    check_nginx "transmission" || BAD=true
else
    echo_log_only "No transmission instance was running, skipping nginx check"
fi

evaluate_bad "transmission"
