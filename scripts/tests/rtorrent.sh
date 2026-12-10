#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

readarray -t users < <(_get_user_list)
for user in "${users[@]}"; do
    # set up for the master at install and for each user added since: a user from before has no .rtorrent.rc
    _test_as "$user" -f "/home/$user/.rtorrent.rc" || {
        echo_log_only "rTorrent is not set up for $user, skipping"
        continue
    }
    systemctl -q is-enabled "rtorrent@$user" || {
        echo_warn "rtorrent@$user is not enabled"
        BAD=true
    }
    check_service "rtorrent@$user" || BAD=true
done

evaluate_bad "rtorrent"
