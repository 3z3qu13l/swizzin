#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

check_service "bazarr" || BAD="true"
check_port "bazarr" || BAD="true"
# its own basic login: other local accounts must not get in without it. At /bazarr/ behind nginx
url=http://127.0.0.1:6767/
[[ -f /install/.nginx.lock ]] && url+=bazarr/
check_login_asked "Bazarr" "$url" || BAD="true"
check_nginx "bazarr" || BAD="true"

evaluate_bad "bazarr"
