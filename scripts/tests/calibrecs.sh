#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

check_service "calibrecs" || BAD="true"
check_port "calibrecs" || BAD="true"
# its own login: other local accounts must not get in without it. At /calibrecs/ behind nginx
url=http://127.0.0.1:8089/
[[ -f /install/.nginx.lock ]] && url+=calibrecs/
check_login_asked "The Calibre content server" "$url" || BAD="true"
check_nginx "calibrecs" || BAD="true"

evaluate_bad "calibrecs"
