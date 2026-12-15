#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

readarray -t users < <(_get_user_list)
for user in "${users[@]}"; do
    confpath="/home/${user}/.config/autobrr/config.toml"
    set_up_for autobrr "$user" "$confpath" || continue

    atleastonerunning=true

    check_enabled_service "autobrr@$user" || {
        BAD=true
        continue
    }

    port=$(_user_conf_port "$user" "$confpath" port) || {
        echo_warn "No valid autobrr port in $confpath"
        BAD=true
        continue
    }
    check_user_url "$user" "$port" "$confpath" baseUrl || BAD=true
    # one login per run: autobrr throttles refused ones. Its API answers at the root, not under baseUrl
    check_own_login "The autobrr of $user" login_json "$(local_url "$port")api/auth/login" "$user" || BAD=true
    # without a session it answers 403, which its throttle of refused logins does not count
    check_login_asked "The autobrr of $user" "$(local_url "$port")api/auth/validate" 403 || BAD=true
    db_accounts autobrr "$user" "/home/$user/.config/autobrr/autobrr.db" | check_accounts "The autobrr of $user" "$user" || BAD=true
done

if [[ "$atleastonerunning" = "true" ]]; then
    #Check nginx only once beause if the config works for one, it will work for all
    check_nginx "autobrr" || BAD=true
    evaluate_bad "autobrr"
else
    echo_warn "No autobrr instance was running"
fi
