#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

check_service "jellyfin" || BAD=true
check_port "jellyfin" || BAD=true
# its own login is the only one, nginx asks none. Answered without one only while its first-run wizard is open. Its
# certificate is self-signed
base=$(xml_value BaseUrl 2> /dev/null < /etc/jellyfin/network.xml)
url=$(local_base_url 8920 "$base")
check_login_asked "Jellyfin" "https${url#http}System/Info" 401 -k || BAD=true
check_nginx --open "jellyfin" || BAD=true
# their accounts could try the master's password there, where nginx's limit does not apply
if [[ -f /install/.nginx.lock ]]; then
    for port in 8096 8920; do
        check_local_guard "Jellyfin" "$port" || BAD=true
    done
fi
check_login_limit "Jellyfin" jellyfin/Users/AuthenticateByName{,/} jellyfin/emby/Users/AuthenticateByName jellyfin/Users/0/Authenticate jellyfin/Users/ForgotPassword || BAD=true

evaluate_bad "jellyfin"
