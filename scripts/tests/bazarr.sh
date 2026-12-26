#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

check_service "bazarr" || BAD="true"
check_port 6767 || BAD="true"
check_login_guard "Bazarr" 6767 || BAD="true"
# its own basic login: other local accounts must not get in without it. At its base_url: /bazarr/ behind nginx, and
# still after box remove nginx
#shellcheck source=sources/functions/bazarr
. /etc/swizzin/sources/functions/bazarr
base=$(_as_user "$(stat -c %U /opt/bazarr)" sed -n '/^general:$/,/^[^ ]/ s/^  base_url: //p' "$bazarr_config")
check_login_asked "Bazarr" "$(local_base_url 6767 "$base")" || BAD="true"
check_nginx "bazarr" || BAD="true"
check_login_limit "Bazarr" bazarr/api/system/account{,/} || BAD="true"

evaluate_bad "bazarr"
