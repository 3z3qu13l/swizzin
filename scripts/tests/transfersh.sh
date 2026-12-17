#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/transfersh
. /etc/swizzin/sources/functions/transfersh

check_service "transfersh" || BAD=true
check_own_port "transfersh" || BAD=true
# it takes uploads with the login nginx hands it only: every local account reaches its port. An empty upload, which it
# refuses (400) once past the login
check_login_asked "transfer.sh" "http://127.0.0.1:$(_transfersh_port)/swizzin-test.txt" 401 -X PUT --data-binary '' || BAD=true
check_nginx --open "transfersh/" || BAD=true

evaluate_bad "transfersh"
