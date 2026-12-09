#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

readarray -t users < <(_get_user_list)
for user in "${users[@]}"; do
    systemctl -q is-enabled "netronome@$user" || {
        echo_log_only "netronome@$user is not enabled, skipping"
        continue
    }

    atleastonerunning=true

    check_service "netronome@$user" || {
        BAD=true
        continue
    }

    confpath="/home/${user}/.config/netronome/config.toml"
    port=$(_user_conf_port "$user" "$confpath" port) || {
        echo_warn "No valid netronome port in $confpath"
        BAD=true
        continue
    }
    _curl_user_config "$user" | check_port_curl "$port" "-K -" || BAD=true
done

if [[ "$atleastonerunning" = "true" ]]; then
    #Check nginx only once beause if the config works for one, it will work for all
    check_nginx "netronome" || BAD=true
    evaluate_bad "netronome"
else
    echo_warn "No netronome instance was running"
fi
