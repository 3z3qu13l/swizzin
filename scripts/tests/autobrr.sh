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
done

if [[ "$atleastonerunning" = "true" ]]; then
    #Check nginx only once beause if the config works for one, it will work for all
    check_nginx "autobrr" || BAD=true
    evaluate_bad "autobrr"
else
    echo_warn "No autobrr instance was running"
fi
