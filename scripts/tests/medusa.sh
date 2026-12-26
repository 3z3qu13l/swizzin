#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

# The web root is /medusa: the port answers 404 on /, so only check it is open.
check_service "medusa" || BAD=true
check_port "medusa" || BAD=true
check_login_guard "Medusa" 8081 || BAD=true
# its own login (the master's, set by the install), asked on its own port too
check_sickbeard_login medusa || BAD=true
check_nginx "medusa" || BAD=true

evaluate_bad "medusa"
