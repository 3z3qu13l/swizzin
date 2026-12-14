#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

check_service "kavita" || BAD=true
check_own_port "kavita" || BAD=true
check_nginx --open "kavita" || BAD=true

evaluate_bad "kavita"
