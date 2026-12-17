#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

readarray -t users < <(_get_user_list)
for user in "${users[@]}"; do
    set_up_for rTorrent "$user" "/home/$user/.rtorrent.rc" || continue
    check_service "rtorrent@$user" || BAD=true
done

evaluate_bad "rtorrent"
