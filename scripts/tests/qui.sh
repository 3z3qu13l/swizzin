#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

readarray -t users < <(_get_user_list)
for user in "${users[@]}"; do
    systemctl -q is-enabled "qui@$user" || {
        echo_log_only "qui@$user is not enabled, skipping"
        continue
    }

    atleastonerunning=true

    check_service "qui@$user" || {
        BAD=true
        continue
    }

    confpath="/home/${user}/.config/qui/config.toml"
    port=$(_user_conf_port "$user" "$confpath" port) || {
        echo_warn "No valid qui port in $confpath"
        BAD=true
        continue
    }
    # qui answers 404 off its baseUrl (/qui/ as installed)
    base=$(_as_user "$user" timeout 5 sed -nE 's/^baseUrl[[:space:]]*=[[:space:]]*"([^"]*)".*/\1/p' "$confpath" 2> /dev/null | head -1)
    url=$(local_url "$port" "$base")
    echo_log_only "Checking if $url is reachable via curl"
    _curl_user_config "$user" | curl -sSfLk -K - "$url" -o /dev/null >> "$log" 2>&1 || {
        echo_warn "Querying $url failed"
        BAD=true
    }
done

if [[ "$atleastonerunning" = "true" ]]; then
    #Check nginx only once beause if the config works for one, it will work for all
    check_nginx "qui" || BAD=true
    evaluate_bad "qui"
else
    echo_warn "No qui instance was running"
fi
