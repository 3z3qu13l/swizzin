#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/qbittorrent
. /etc/swizzin/sources/functions/qbittorrent

readarray -t users < <(_get_user_list)
for user in "${users[@]}"; do
    systemctl -q is-enabled "qbittorrent@$user" || {
        echo_log_only "qbittorrent@$user is not enabled, skipping"
        continue
    }

    atleastonerunning=true

    check_service "qbittorrent@$user" || {
        BAD=true
        continue
    }

    port=$(qbittorrent_webui_setting "$user" Port)
    _curl_user_config "$user" | check_port_curl "$port" "-K -" || BAD=true
done

if [[ "$atleastonerunning" = "true" ]]; then
    #Check nginx only once beause if the config works for one, it will work for all
    check_nginx "qbittorrent" || BAD=true
    evaluate_bad "qbittorrent"
else
    echo_warn "No qbittorrent instance was running"
fi
