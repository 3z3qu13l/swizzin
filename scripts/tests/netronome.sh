#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

readarray -t users < <(_get_user_list)
for user in "${users[@]}"; do
    confpath="/home/${user}/.config/netronome/config.toml"
    set_up_for netronome "$user" "$confpath" || continue

    atleastonerunning=true

    check_enabled_service "netronome@$user" || {
        BAD=true
        continue
    }

    port=$(_user_conf_port "$user" "$confpath" port) || {
        echo_warn "No valid netronome port in $confpath"
        BAD=true
        continue
    }
    check_user_url "$user" "$port" "$confpath" base_url || BAD=true
done

if [[ "$atleastonerunning" = "true" ]]; then
    #Check nginx only once beause if the config works for one, it will work for all
    check_nginx "netronome" || BAD=true
    evaluate_bad "netronome"
else
    echo_warn "No netronome instance was running"
fi
