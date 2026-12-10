#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

readarray -t users < <(_get_user_list)
for user in "${users[@]}"; do
    confpath="/home/${user}/nzbget/nzbget.conf"
    set_up_for NZBGet "$user" "$confpath" || continue

    atleastonerunning=true

    check_enabled_service "nzbget@$user" || {
        BAD=true
        continue
    }
    port=$(_user_conf_port "$user" "$confpath" ControlPort) || {
        echo_warn "No valid ControlPort in $confpath"
        BAD=true
        continue
    }
    # NZBGet answers, and asks for its login: other local accounts must not get in without it
    check_login_asked "NZBGet of ${user}" "http://127.0.0.1:${port}/jsonrpc/version" || BAD=true
done

if [[ "$atleastonerunning" = "true" ]]; then
    #Check nginx only once beause if the config works for one, it will work for all
    check_nginx "nzbget" || BAD=true
    evaluate_bad "nzbget"
else
    echo_warn "No nzbget instance was running"
fi
