#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

# The web root is /sickgear: the port answers 404 on /, so only check it is open.
check_service "sickgear" || BAD=true
check_port "sickgear" || BAD=true
check_nginx "sickgear" || BAD=true

evaluate_bad "sickgear"
