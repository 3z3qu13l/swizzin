#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

readarray -t users < <(_get_user_list)
for user in "${users[@]}"; do
    # every user has one since the install sets them all up; a user from before an older install has no .rtorrent.rc
    set_up_for rTorrent "$user" "/home/$user/.rtorrent.rc" || continue
    check_enabled_service "rtorrent@$user" || BAD=true
done

evaluate_bad "rtorrent"
