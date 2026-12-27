#!/usr/bin/env bash
# Resilio Sync has its own nginx server block on port 8888, not a /btsync location; without nginx its web UI listens
# there itself, on the server's address

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/btsync
. /etc/swizzin/sources/functions/btsync

check_service "resilio-sync" || BAD=true
listen=$(btsync_listen)
check_port "${listen##*:}" || BAD=true
# its own login, the only one without nginx
check_login_asked "Resilio Sync" "$(local_url https "${listen%:*}" "${listen##*:}")gui/" 401 -k || BAD=true
# the server block, not the nginx lock: a server that had both keeps Resilio on its address until box upgrade nginx
if [[ -f $btsync_nginx_conf ]]; then
    check_login_guard "Resilio Sync" "${listen##*:}" || BAD=true
    echo_log_only "Checking if Resilio Sync is reachable via nginx"
    _curl_user_config "$(_get_master_username)" | curl -sSfk --connect-timeout 10 --max-time 30 -K - "https://127.0.0.1:${btsync_port}/gui/" -o /dev/null >> "$log" 2>&1 || {
        echo_warn "Querying https://127.0.0.1:${btsync_port}/gui/ failed"
        BAD=true
    }
    check_nginx_auth "https://127.0.0.1:${btsync_port}/gui/" || BAD=true
fi

evaluate_bad "btsync"
