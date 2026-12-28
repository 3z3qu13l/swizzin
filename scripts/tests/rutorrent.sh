#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/rutorrent
. /etc/swizzin/sources/functions/rutorrent

# _share_page <link>: prints the page of a public share link, then its status on its own line
_share_page() {
    curl -sk --connect-timeout 10 --max-time 30 -w '\n%{http_code}' "https://127.0.0.1/fancyindex/share.php/$1" 2>> "$log"
}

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
        # who can open its sockets runs what they want as the user
        if [[ $(systemctl show -p User --value "swizzin-rutorrent@${user}.service") != "$user" ]] || ! systemctl is-active -q "swizzin-rutorrent@${user}.service"; then
            echo_warn "The ruTorrent of $user does not run as $user: run box update, then see journalctl -u swizzin-rutorrent@${user}"
            BAD="true"
        fi
        for path in "/run/swizzin-rutorrent/$user.sock" "/run/swizzin-rutorrent/$user.share.sock"; do
            [[ $(stat -c '%U %a' "$path" 2>> "$log") == "www-data 600" ]] && continue
            echo_warn "$path is missing or open to more than nginx: run box update"
            BAD="true"
        done
        others=() any=()
        for other in "${users[@]}"; do
            [[ $other != "$user" ]] || continue
            for path in "/srv/rutorrent/share/users/$other" "/srv/rutorrent/conf/users/$other" "/run/$other/.rtorrent.sock"; do
                others+=("$path")
                any+=(-o -r "$path" -o -w "$path")
            done
        done
        # all of them in one try first: one program for each user, not for each pair of users
        if ((${#any[@]})) && _test_as "$user" "${any[@]:1}"; then
            for path in "${others[@]}"; do
                { _test_as "$user" -r "$path" || _test_as "$user" -w "$path"; } || continue
                echo_warn "$user can open $path, which is another user's ruTorrent: run box update"
                BAD="true"
            done
        fi
    done

    # the users' settings and tracker logins are there. A file name: the folders answer 403 without that rule too
    for folder in conf share; do
        code=$(_curl_user_config "$(_get_master_username)" | curl -sk --connect-timeout 10 --max-time 30 -K - "https://127.0.0.1/rutorrent/${folder}/swizzin-test" -o /dev/null -w '%{http_code}' 2>> "$log")
        if [[ $code != 403 ]]; then
            echo_warn "nginx answered $code, not 403, under /rutorrent/${folder}/: the users' ruTorrent settings may be readable by the others. Run box update"
            BAD="true"
        fi
    done

    if [[ -d /srv/rutorrent/plugins/filemanager-share ]]; then
        # a link to a share that does not exist: ruTorrent opens it and finds no file. An invented one stops at nginx
        link=$(cat "/srv/rutorrent/conf/users/$(_get_master_username)/share.id" 2> /dev/null)-$(printf '0%.0s' {1..32})
        if [[ $(_share_page "$link") != $'File not found\n404' ]]; then
            echo_warn "ruTorrent's public share links do not open (see $log and /var/log/rutorrent): run box update, or install their plugin again with box rtx"
            BAD="true"
        fi
        if ! grep -q '<center>nginx' <<< "$(_share_page "0000000000000000-${link#*-}")"; then
            echo_warn "nginx does not refuse an invented share link as it should"
            BAD="true"
        fi
        check_login_limit -d pw=x "ruTorrent's share links" "fancyindex/share.php/$link" || BAD="true"
    fi
fi

evaluate_bad "rutorrent"
