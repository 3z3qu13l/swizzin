#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

readarray -t users < <(_get_user_list)
for user in "${users[@]}"; do
    confpath="/home/${user}/.config/qui/config.toml"
    set_up_for qui "$user" "$confpath" || continue

    atleastonerunning=true

    check_enabled_service "qui@$user" || {
        BAD=true
        continue
    }

    port=$(_user_conf_port "$user" "$confpath" port) || {
        echo_warn "No valid qui port in $confpath"
        BAD=true
        continue
    }
    check_user_url "$user" "$port" "$confpath" baseUrl || BAD=true
    # one login per run: qui throttles refused ones
    check_own_login "The qui of $user" login_json "$(user_local_url "$user" "$port" "$confpath" baseUrl)api/auth/login" "$user" || BAD=true
    # without a session it answers 403, which its throttle of refused logins does not count
    check_login_asked "The qui of $user" "$(user_local_url "$user" "$port" "$confpath" baseUrl)api/auth/me" 403 || BAD=true
    db_accounts qui "$user" "/home/$user/.config/qui/qui.db" | check_accounts "The qui of $user" "$user" || BAD=true
done

if [[ "$atleastonerunning" = "true" ]]; then
    #Check nginx only once beause if the config works for one, it will work for all
    check_nginx "qui" || BAD=true
    evaluate_bad "qui"
else
    echo_warn "No qui instance was running"
fi
