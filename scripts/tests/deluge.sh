#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

readarray -t users < <(_get_user_list)
for user in "${users[@]}"; do
    set_up_for Deluge "$user" "/home/$user/.config/deluge/core.conf" || continue

    check_enabled_service "deluged@$user" || {
        BAD=true
        continue
    }

    d_port=$(_as_user "$user" jq -r '.["daemon_port"]' /home/"$user"/.config/deluge/core.conf | grep -e '^[0-9]*$')
    check_port "$d_port" || BAD=true
done

evaluate_bad "deluge"
