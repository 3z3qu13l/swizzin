#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/komga
. /etc/swizzin/sources/functions/komga

check_service "komga" || BAD=true
check_own_port "komga" || BAD=true
# its own login is the only one once it is claimed, nginx then asks none
check_login_asked "Komga" "$(_komga_api)/api/v1/libraries" || BAD=true
check_nginx --open "komga" || BAD=true

check_refused_banned "Komga" komga/api/v1/libraries -H $'Authorization:\tBasic eDp4' || BAD=true

# their accounts could try the master's password there, where nginx's limit does not apply
[[ ! -f /install/.nginx.lock ]] || check_local_guard "Komga" "$(_komga_port)" || BAD=true

evaluate_bad "komga"
