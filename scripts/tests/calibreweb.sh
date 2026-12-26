#!/usr/bin/env bash
# calibre-web tests: its own login is the only one, nginx asks none

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

check_service "calibreweb" || BAD=true
check_port_curl 8083 || BAD=true
# without a session it sends to its login page; 200 would mean its anonymous browsing is on
check_login_asked "calibre-web" "http://127.0.0.1:8083/" 302 || BAD=true
check_nginx --open "calibreweb" || BAD=true

check_refused_banned "calibre-web" calibreweb/opds -H $'Authorization:\tBasic eDp4' || BAD=true

# their accounts could try the master's password there, where nginx's limit does not apply
[[ ! -f /install/.nginx.lock ]] || check_local_guard "calibre-web" 8083 || BAD=true

evaluate_bad "calibreweb"
