#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

# The web root is /sickchill: the port answers 404 on /, so only check it is open.
check_service "sickchill" || BAD=true
check_port "sickchill" || BAD=true
check_nginx "sickchill" || BAD=true

evaluate_bad "sickchill"
