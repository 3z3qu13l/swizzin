#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/sportarr
. /etc/swizzin/sources/functions/sportarr

check_service "sportarr" || BAD=true
check_port_curl "$(sportarr_port)" || BAD=true
check_nginx "sportarr" || BAD=true

evaluate_bad "sportarr"
