#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

require_nginx "ruTorrent" || BAD="true"
check_nginx "rutorrent" || BAD="true"

if [[ -f /install/.nginx.lock ]]; then
    readarray -t users < <(_get_user_list)
    for user in "${users[@]}"; do
        set_up_for rTorrent "$user" "/home/$user/.rtorrent.rc" || continue
        echo_log_only "Checking that ruTorrent reaches the rTorrent of $user"
        # the page is static: httprpc's totals go through PHP to the user's rTorrent, and answer 500 when either is down.
        # Sent as an API client sends it, without Origin or Referer. The password goes to curl on stdin, out of the process list
        url=https://127.0.0.1/rutorrent/plugins/httprpc/action.php
        if ! _curl_user_config "$user" | curl -sSfk --connect-timeout 10 --max-time 30 -K - -d mode=ttl "$url" -o /dev/null >> "$log" 2>&1; then
            echo_warn "ruTorrent could not log in to or reach the rTorrent of $user"
            BAD="true"
        # what a page of another site would send: its CSRF check refuses it
        elif code=$(_curl_user_config "$user" | curl -sk --connect-timeout 10 --max-time 30 -K - -H 'Origin: https://evil.example' -d mode=ttl "$url" -o /dev/null -w '%{http_code}' 2>> "$log") && [[ $code != 403 ]]; then
            echo_warn "ruTorrent answered $code, not 403, to a request from another site with the login of $user"
            BAD="true"
        fi
    done
fi

# nginx starts without the socket of the public share links, which then answer 502
socket=$(sed -n 's|^ *fastcgi_pass unix:\(.*\);|\1|p' /etc/nginx/apps/rutorrent-public.conf 2> /dev/null)
if [[ -n $socket && ! -S $socket ]]; then
    echo_warn "The PHP socket of ruTorrent's public share links is missing: ${socket}"
    BAD=true
fi

evaluate_bad "rutorrent"
