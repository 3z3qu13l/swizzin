#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/jellyfin
. /etc/swizzin/sources/functions/jellyfin

check_service "jellyfin" || BAD=true
check_port 8920 || BAD=true
# its own login is the only one, nginx asks none. Answered without one only while its first-run wizard is open. Its
# certificate is self-signed
base=$(_read_owned "$jellyfin_xml" | xml_value BaseUrl 2> /dev/null)
url=$(local_base_url 8920 "$base")
check_login_asked "Jellyfin" "https${url#http}System/Info" 401 -k || BAD=true
check_nginx --open "jellyfin" || BAD=true
check_login_guard "Jellyfin" 8096 8920 || BAD=true
check_login_limit "Jellyfin" jellyfin/Users/AuthenticateByName{,/} jellyfin/emby/Users/AuthenticateByName jellyfin/Users/0/Authenticate jellyfin/Users/ForgotPassword || BAD=true

evaluate_bad "jellyfin"
