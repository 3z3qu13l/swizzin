#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

readarray -t users < <(_get_user_list)
for user in "${users[@]}"; do
    set_up_for "Deluge's web UI" "$user" "/home/$user/.config/deluge/web.conf" || continue

    atleastonerunning=true

    check_enabled_service "deluge-web@$user" || {
        BAD=true
        continue
    }

    web_port=$(_as_user "$user" jq -r '.["port"]' /home/"$user"/.config/deluge/web.conf | grep -e '^[0-9]*$')
    _curl_user_config "$user" | check_port_curl "$web_port" "-K -" || BAD=true
done

if [[ "$atleastonerunning" = "true" ]]; then
    #Check nginx only once beause if the config works for one, it will work for all
    check_nginx "deluge" || BAD=true
    evaluate_bad "delugeweb"
else
    echo_warn "No deluge-web instance was running"
fi
