#!/usr/bin/env bash
# Gotify tests: its port is in its own settings, not in scripts/nginx/gotify.sh

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/gotify
. /etc/swizzin/sources/functions/gotify

check_service "gotify" || BAD=true
check_own_port "gotify" || BAD=true
# its own login is the only one, nginx asks none
if port=$(_user_conf_port "$(_get_master_username)" "$(_gotify_dir)/gotify-server.env" GOTIFY_SERVER_PORT); then
    check_login_asked "Gotify" "http://127.0.0.1:${port}/current/user" || BAD=true
else
    echo_warn "No valid GOTIFY_SERVER_PORT in $(_gotify_dir)/gotify-server.env"
    BAD=true
fi
check_nginx --open "gotify" || BAD=true

# after a tab, as Gotify also takes it
check_login_limit -H $'Authorization:\tBasic eDp4' "Gotify" gotify/current/user || BAD=true

# their accounts could try the master's password there, where nginx's limit does not apply
[[ -z $port || ! -f /install/.nginx.lock ]] || check_local_guard "Gotify" "$port" || BAD=true

evaluate_bad "gotify"
