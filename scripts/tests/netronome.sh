#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

user=$(_get_master_username)
confpath="/home/${user}/.config/netronome/config.toml"
check_service "netronome@$user" || BAD=true
if port=$(_user_conf_port "$user" "$confpath" port); then
    check_user_url "$user" "$port" "$confpath" base_url || BAD=true
    [[ ! -f /install/.nginx.lock ]] || check_local_guard "Netronome" "$port" || BAD=true
    check_login_asked "Netronome" "$(user_local_url "$user" "$port" "$confpath" base_url)api/speedtest/history" || BAD=true
else
    echo_warn "No valid netronome port in $confpath"
    BAD=true
fi
check_nginx "netronome" || BAD=true

evaluate_bad "netronome"
