#!/usr/bin/env bash
# Ombi tests: its own login is the only one once its admin exists, nginx then asks none

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/ombi
. /etc/swizzin/sources/functions/ombi

check_service "ombi" || BAD=true
check_port_curl 3000 || BAD=true
# its API, at its base URL
check_login_asked "Ombi" "$(_ombi_url)/api/v1/Identity/Users" || BAD=true
check_nginx --open "ombi" || BAD=true

check_login_limit "Ombi" ombi/api/v1/Token{,/} ombi/API/v1/token || BAD=true

# their accounts could try the master's password there, where nginx's limit does not apply
[[ ! -f /install/.nginx.lock ]] || check_local_guard "Ombi" 3000 || BAD=true

evaluate_bad "ombi"
