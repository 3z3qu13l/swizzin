#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

check_nginx "rutorrent" || BAD="true"

if [[ -f /install/.nginx.lock ]]; then
    readarray -t users < <(_get_user_list)
    for user in "${users[@]}"; do
        set_up_for rTorrent "$user" "/home/$user/.rtorrent.rc" || continue
        echo_log_only "Checking that ruTorrent reaches the rTorrent of $user"
        # the page is static: httprpc's totals go through PHP to the user's rTorrent, and answer 500 when either is down.
        # The password goes to curl on stdin, out of the process list
        _curl_user_config "$user" | curl -sSfk --connect-timeout 10 --max-time 30 -K - -d mode=ttl https://127.0.0.1/rutorrent/plugins/httprpc/action.php -o /dev/null >> "$log" 2>&1 || {
            echo_warn "ruTorrent could not log in to or reach the rTorrent of $user"
            BAD="true"
        }
    done
fi

evaluate_bad "rutorrent"
