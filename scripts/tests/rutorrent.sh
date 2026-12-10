#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

check_nginx "rutorrent" || BAD="true"

if [[ -f /install/.nginx.lock ]]; then
    readarray -t users < <(_get_user_list)
    for user in "${users[@]}"; do
        systemctl -q is-enabled "rtorrent@$user" || {
            echo_log_only "rtorrent@$user is not enabled, skipping"
            continue
        }
        echo_log_only "Checking that ruTorrent reaches the rTorrent of $user"
        password=$(_get_user_password "$user")
        password=${password//\\/\\\\}
        # the page is static: httprpc's totals go through PHP to the user's rTorrent, and answer 500 when either is down.
        # The password goes to curl on stdin, out of the process list
        curl -sSfk --max-time 30 -K - -d mode=ttl https://127.0.0.1/rutorrent/plugins/httprpc/action.php -o /dev/null >> "$log" 2>&1 <<< "user = \"${user}:${password//\"/\\\"}\"" || {
            echo_warn "ruTorrent could not log in to or reach the rTorrent of $user"
            BAD="true"
        }
    done
fi

evaluate_bad "rutorrent"
