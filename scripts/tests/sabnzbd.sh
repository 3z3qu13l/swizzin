#!/usr/bin/env bash
# SABnzbd tests: the site password, then its own login, which other local accounts reach its port with

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

user=$(_get_master_username)
conf=/home/$user/.config/sabnzbd/sabnzbd.ini
check_service "sabnzbd" || BAD=true
if port=$(_user_conf_port "$user" "$conf" port); then
    check_port "$port" || BAD=true
    # without a session its config page sends to its login page, at its url_base. Not its main page, which also
    # sends to its setup wizard while it has no news server
    base=$(_as_user "$user" sed -n 's/^url_base = //p' "$conf" 2> /dev/null | head -1)
    check_login_asked "SABnzbd" "$(local_base_url "$port" "$base")config" login || BAD=true
    # behind nginx, one from outside the server's network too: with inet_exposure 0, SABnzbd refuses it (403)
    if [[ -f /install/.nginx.lock ]] && ! _as_user "$user" grep -q '^inet_exposure = [1-3]$' "$conf" 2> /dev/null; then
        answer=$(_nobody_get "$(local_base_url "$port" "$base")login" -L -o /dev/null -H 'X-Forwarded-For: 203.0.113.1')
        if [[ ${answer##*$'\n'} != 200 ]]; then
            echo_warn "SABnzbd answered ${answer##*$'\n'} to a visitor from the Internet, not its login page: run box upgrade nginx"
            BAD=true
        fi
    fi
else
    echo_warn "No valid SABnzbd port in $conf"
    BAD=true
fi
check_nginx "sabnzbd" || BAD=true

evaluate_bad "sabnzbd"
