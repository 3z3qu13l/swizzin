#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/qbittorrent
. /etc/swizzin/sources/functions/qbittorrent

# qbt_login <url> <who>: 0 when qBittorrent takes who's swizzin login (200, 204 since 5.3), 1 when it refuses it ("Fails." before 5.2, 401
# since), 2 for any other answer
qbt_login() {
    local out code
    out=$(login_body "$2" '"username=\($u | @uri)&password=\(. | @uri)"' |
        curl -s --connect-timeout 10 --max-time 30 --data-binary @- -w '\n%{http_code}' "$1")
    code=${out##*$'\n'}
    case $code in
        200 | 204)
            [[ ${out%$'\n'*} == Fails. ]] && return 1
            return 0
            ;;
        401) return 1 ;;
        403) echo_warn "qBittorrent at $1 bans 127.0.0.1, nginx's address too, after failed logins: restart it, or wait for WebUI\\BanDuration" ;;
    esac
    echo_log_only "$1 answered $code to a login"
    return 2
}

readarray -t users < <(_get_user_list)
for user in "${users[@]}"; do
    set_up_for qBittorrent "$user" "/home/$user/.config/qBittorrent/qBittorrent.conf" || continue

    atleastonerunning=true

    check_enabled_service "qbittorrent@$user" || {
        BAD=true
        continue
    }

    port=$(qbittorrent_webui_setting "$user" Port)
    _valid_port "$port" || {
        echo_warn "No valid qBittorrent web UI port for $user"
        BAD=true
        continue
    }
    # through its login API, never HTTP auth: _retry_fresh would repeat a refused login until qBittorrent bans 127.0.0.1
    check_port "$port" || BAD=true
    check_own_login "The qBittorrent of $user" qbt_login "http://127.0.0.1:${port}/api/v2/auth/login" "$user" || BAD=true
    # without a session its API answers 403, not counted as a refused login; 200: it lets 127.0.0.1 in with no login
    # (WebUI\LocalHostAuth=false, or an address in WebUI\AuthSubnetWhitelist)
    check_login_asked "The qBittorrent of $user" "http://127.0.0.1:${port}/api/v2/app/version" 403 || BAD=true
    # its one web UI account: the login of no other user opens it
    qbittorrent_webui_setting "$user" Username | check_accounts "The qBittorrent of $user" "$user" || BAD=true
done

if [[ "$atleastonerunning" = "true" ]]; then
    #Check nginx only once beause if the config works for one, it will work for all
    check_nginx "qbittorrent" || BAD=true
    evaluate_bad "qbittorrent"
else
    echo_warn "No qbittorrent instance was running"
fi
