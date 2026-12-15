#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

# deluge_web_login <url> <who>: 0 when deluge-web takes who's swizzin password, 1 when it refuses it, 2 for any other answer
deluge_web_login() {
    local result
    result=$(login_body "$2" '{method: "auth.login", params: [.], id: 1}' |
        curl -sk --connect-timeout 10 --max-time 30 -H 'Content-Type: application/json' --data-binary @- "$1" | jq -r '.result' 2> /dev/null)
    case $result in
        true) return 0 ;;
        false) return 1 ;;
    esac
    echo_log_only "$1 gave no login result"
    return 2
}

# deluge_web_login_asked <name> <url>: fails unless deluge-web, called without a session, answers "Not authenticated"
# (error code 1, in a 200). It counts no refused login, it only logs those of auth.login
deluge_web_login_asked() {
    local code
    code=$(curl -sk --connect-timeout 10 --max-time 30 -H 'Content-Type: application/json' \
        --data-binary '{"method": "web.get_hosts", "params": [], "id": 1}' "$2" | jq -r '.error.code // empty' 2> /dev/null)
    [[ $code == 1 ]] && return 0
    echo_warn "$1 did not ask for its login on $2 (error code ${code:-none}, 1 expected)"
    return 1
}

readarray -t users < <(_get_user_list)
for user in "${users[@]}"; do
    conf=/home/$user/.config/deluge/web.conf
    set_up_for "Deluge's web UI" "$user" "$conf" || continue

    atleastonerunning=true

    check_enabled_service "deluge-web@$user" || {
        BAD=true
        continue
    }

    web_port=$(_as_user "$user" jq -r '.["port"]' "$conf" | grep -e '^[0-9]*$')
    _valid_port "$web_port" || {
        echo_warn "No valid Deluge web port for $user"
        BAD=true
        continue
    }
    # off nginx, deluge-web serves HTTPS. web.conf holds two JSON objects, its version then its settings
    scheme=http
    [[ $(_as_user "$user" jq -r '.https // empty' "$conf" | tail -1) == true ]] && scheme=https
    # its login is one password, the user's: no account name to check
    check_own_login "The Deluge web UI of $user" deluge_web_login "${scheme}://127.0.0.1:${web_port}/json" "$user" || BAD=true
    deluge_web_login_asked "The Deluge web UI of $user" "${scheme}://127.0.0.1:${web_port}/json" || BAD=true
done

if [[ "$atleastonerunning" = "true" ]]; then
    #Check nginx only once beause if the config works for one, it will work for all
    check_nginx "deluge" || BAD=true
    evaluate_bad "delugeweb"
else
    echo_warn "No deluge-web instance was running"
fi
