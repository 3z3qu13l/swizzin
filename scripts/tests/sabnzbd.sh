#!/usr/bin/env bash
# SABnzbd tests: the site password, then its own login, which other local accounts reach its port with

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

user=$(_get_master_username)
conf=/home/$user/.config/sabnzbd/sabnzbd.ini
check_service "sabnzbd" || BAD=true
if port=$(_user_conf_port "$user" "$conf" port); then
    check_port "$port" || BAD=true
    # without a session its config page sends to its login page (303), at its url_base. Not its main page, which also
    # sends to its setup wizard while it has no news server
    base=$(_as_user "$user" sed -n 's/^url_base = //p' "$conf" 2> /dev/null | head -1)
    check_login_asked "SABnzbd" "$(local_base_url "$port" "$base")config/" 303 || BAD=true
else
    echo_warn "No valid SABnzbd port in $conf"
    BAD=true
fi
check_nginx "sabnzbd" || BAD=true

evaluate_bad "sabnzbd"
