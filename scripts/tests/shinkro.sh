#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

user=$(_get_master_username)
confpath="/home/${user}/.config/shinkro/config.toml"
check_service "shinkro@$user" || BAD=true
if port=$(_user_conf_port "$user" "$confpath" Port); then
    check_user_url "$user" "$port" "$confpath" BaseUrl || BAD=true
    [[ ! -f /install/.nginx.lock ]] || check_local_guard "Shinkro" "$port" || BAD=true
    check_login_asked "Shinkro" "$(user_local_url "$user" "$port" "$confpath" BaseUrl)api/config" 403 || BAD=true
else
    echo_warn "No valid shinkro Port in $confpath"
    BAD=true
fi
check_nginx "shinkro" || BAD=true

evaluate_bad "shinkro"
