#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/kavita
. /etc/swizzin/sources/functions/kavita

check_service "kavita" || BAD=true
check_own_port "kavita" || BAD=true
# its own login is the only one once it has an admin, nginx then asks none
check_login_asked "Kavita" "$(_kavita_api)/api/settings" || BAD=true
check_nginx --open "kavita" || BAD=true

evaluate_bad "kavita"
