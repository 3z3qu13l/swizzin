#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

readarray -t users < <(_get_user_list)
for user in "${users[@]}"; do
    set_up_for Deluge "$user" "/home/$user/.config/deluge/core.conf" || continue

    check_service "deluged@$user" || {
        BAD=true
        continue
    }

    d_port=$(_as_user "$user" jq -r '.["daemon_port"]' /home/"$user"/.config/deluge/core.conf | grep -e '^[0-9]*$')
    check_port "$d_port" || BAD=true
    check_local_guard "The Deluge daemon of $user" "$d_port" || BAD=true
    # its daemon takes this user's login and localclient's (the user's own Deluge clients) only: names, never passwords
    # shellcheck disable=SC2016 # the $ are awk's
    _as_user "$user" awk -F: '!/^[[:space:]]*#/ && NF {print $1}' "/home/$user/.config/deluge/auth" 2> /dev/null |
        check_accounts "The Deluge daemon of $user" "$user" localclient || BAD=true
done

evaluate_bad "deluge"
