#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

# Jackett answers "400 Cookies required" to a client that does not send back its cookies.
check_service "jackett@$(_get_master_username)" || BAD=true
check_port_curl "jackett" "-b /dev/null" || BAD=true
check_nginx "jackett" "-b /dev/null" || BAD=true

evaluate_bad "jackett"
