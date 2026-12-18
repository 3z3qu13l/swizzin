#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

# run all functions, if one fails, mark as bad
check_service "nzbhydra" || BAD="true"
check_port "nzbhydra" || BAD="true"
# its own basic login: other local accounts must not get in without it. At its urlBase: /nzbhydra/ behind nginx, and
# still after box remove nginx
#shellcheck source=sources/functions/nzbhydra
. /etc/swizzin/sources/functions/nzbhydra
master=$(_get_master_username)
base=$(_as_user "$master" sed -n 's/^ *urlBase: //p' "$(nzbhydra_config "$master")")
check_login_asked "NZBHydra" "$(local_base_url 5076 "$base")" || BAD="true"
check_nginx "nzbhydra" || BAD="true"

evaluate_bad "nzbhydra"
