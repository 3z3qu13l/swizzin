#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

# run all functions, if one fails, mark as bad
check_service "nzbhydra" || BAD="true"
check_port "nzbhydra" || BAD="true"
# its own basic login: other local accounts must not get in without it. At /nzbhydra/ behind nginx
url=http://127.0.0.1:5076/
[[ -f /install/.nginx.lock ]] && url+=nzbhydra/
check_login_asked "NZBHydra" "$url" || BAD="true"
check_nginx "nzbhydra" || BAD="true"

evaluate_bad "nzbhydra"
