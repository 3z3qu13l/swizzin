#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

readarray -t users < <(_get_user_list)
for user in "${users[@]}"; do
    systemctl -q is-enabled "nzbget@$user" || {
        echo_log_only "nzbget@$user is not enabled, skipping"
        continue
    }

    atleastonerunning=true

    check_service "nzbget@$user" || {
        BAD=true
        continue
    }
    confpath="/home/${user}/nzbget/nzbget.conf"
    port=$(grep 'ControlPort' "$confpath" | cut -d= -f2)
    # NZBGet answers, and asks for its login: other local accounts must not get in without it
    code=$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:${port}/jsonrpc/version")
    if [[ $code == 000 ]]; then
        echo_warn "NZBGet of ${user} did not answer on port ${port}"
        BAD=true
    elif [[ $code != 401 ]]; then
        echo_warn "NZBGet of ${user} answered ${code} without a login, 401 expected"
        BAD=true
    fi
done

if [[ "$atleastonerunning" = "true" ]]; then
    #Check nginx only once beause if the config works for one, it will work for all
    check_nginx "nzbget" || BAD=true
    evaluate_bad "nzbget"
else
    echo_warn "No nzbget instance was running"
fi
