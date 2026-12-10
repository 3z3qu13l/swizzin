#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

readarray -t users < <(_get_user_list)
for user in "${users[@]}"; do
    confpath="/home/${user}/.config/shinkro/config.toml"
    set_up_for shinkro "$user" "$confpath" || continue

    atleastonerunning=true

    check_enabled_service "shinkro@$user" || {
        BAD=true
        continue
    }

    port=$(_user_conf_port "$user" "$confpath" Port) || {
        echo_warn "No valid shinkro Port in $confpath"
        BAD=true
        continue
    }
    check_user_url "$user" "$port" "$confpath" BaseUrl || BAD=true
done

if [[ "$atleastonerunning" = "true" ]]; then
    #Check nginx only once because if the config works for one, it will work for all
    check_nginx "shinkro" || BAD=true
    evaluate_bad "shinkro"
else
    echo_warn "No shinkro instance was running"
fi
