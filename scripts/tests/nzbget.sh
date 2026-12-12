#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

user=$(_get_master_username)
confpath="/home/${user}/nzbget/nzbget.conf"
check_enabled_service "nzbget@$user" || BAD=true
if port=$(_user_conf_port "$user" "$confpath" ControlPort); then
    # NZBGet answers, and asks for its login: other local accounts must not get in without it
    check_login_asked "NZBGet" "http://127.0.0.1:${port}/jsonrpc/version" || BAD=true
else
    echo_warn "No valid ControlPort in $confpath"
    BAD=true
fi
check_nginx "nzbget" || BAD=true

evaluate_bad "nzbget"
