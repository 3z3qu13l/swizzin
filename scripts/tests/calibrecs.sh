#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

check_service "calibrecs" || BAD="true"
check_port "calibrecs" || BAD="true"
check_login_guard "The Calibre content server" 8089 || BAD="true"
# its own login: other local accounts must not get in without it. At /calibrecs/ behind nginx. Its index page is
# static and answers without the login: its data does not
url=http://127.0.0.1:8089/
[[ -f /install/.nginx.lock ]] && url+=calibrecs/
url+=ajax/library-info
check_login_asked "The Calibre content server" "$url" || BAD="true"
check_nginx "calibrecs" || BAD="true"

evaluate_bad "calibrecs"
