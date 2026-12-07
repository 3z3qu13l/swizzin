#!/bin/bash
# Installs made before December 2026 let /<app>/api<anything> skip the password, asked it for the calendar feeds and for Bazarr's and Prowlarr's API
changed=()
nginx_ok=
for app in sonarr radarr lidarr readarr prowlarr bazarr; do
    conf=/etc/nginx/apps/${app}.conf
    [[ -f /install/.${app}.lock && -f $conf ]] || continue
    # only the exact line swizzin wrote: a location the admin changed is left alone
    case $app in
        bazarr)
            old='^\s*location /bazarr/api {$'
            edit='/^\s*location \/bazarr\/api {$/,/}/{s|/bazarr/api {|/bazarr/api/ {|;s|auth_request off;|auth_basic off;|;s|\(proxy_pass \S*/bazarr/api\);|\1/;|}'
            ;;
        prowlarr)
            # its regex-looking prefix never matched: the outer ^~ is dropped so that the regex location is checked
            old='^location \^~ /prowlarr(/\[0-9\]+)?/api {$'
            edit='s|^location \^~ /prowlarr {$|location /prowlarr {|;/^location \^~ \/prowlarr(\/\[0-9\]+)?\/api {$/,/^}/{s|^location .*|location ~ ^/prowlarr(/[0-9]+)?/api(/\|$) {|;s|auth_request off;|auth_basic off;|}'
            ;;
        *)
            # the apps serve their calendar at /feed/v<api version>/calendar/, the old location never matched it
            feed=v3
            [[ $app == lidarr || $app == readarr ]] && feed=v1
            cal="^location \^~ /${app}/feed/calendar {\$"
            old=$cal
            # Sonarr's main location gets the ^~ of the others
            edit="s|^location /${app} {\$|location ^~ /${app} {|;s|${cal}|location ^~ /${app}/feed/${feed}/calendar/ {|"
            # 2022 Readarr confs proxy to /readarr/api: a slash on the location only would send /readarr/apiv1/...
            if ! grep -q "proxy_pass .*/${app}/api;" "$conf"; then
                api="^location \(\^~ \)\?/${app}/api {\$"
                old+="\|${api}"
                edit+=";s|${api}|location ^~ /${app}/api/ {|"
            fi
            ;;
    esac
    grep -q "$old" "$conf" || continue
    if [[ -z $nginx_ok ]]; then
        nginx -t >> "$log" 2>&1 && nginx_ok=1 || nginx_ok=0
    fi
    if ((!nginx_ok)); then
        echo_warn "nginx -t already fails, the API and calendar locations of ${app} stay as they are. See $log"
        continue
    fi
    cp -p "$conf" "$conf.bak" || continue
    sed -i "$edit" "$conf"
    changed+=("$app")
done
((${#changed[@]})) || exit 0

echo_progress_start "Fixing the password-free API and calendar locations of ${changed[*]} in nginx"
if nginx -t >> "$log" 2>&1; then
    for app in "${changed[@]}"; do rm -f "/etc/nginx/apps/${app}.conf.bak"; done
    systemctl reload nginx >> "$log" 2>&1
    echo_progress_done
else
    for app in "${changed[@]}"; do mv -f "/etc/nginx/apps/${app}.conf.bak" "/etc/nginx/apps/${app}.conf"; done
    echo_warn "nginx refused the new API and calendar locations, ${changed[*]} keep theirs. See $log"
    echo_progress_done
fi
