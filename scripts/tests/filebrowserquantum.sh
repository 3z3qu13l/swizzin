#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/filebrowserquantum
. /etc/swizzin/sources/functions/filebrowserquantum

check_service "filebrowserquantum" || BAD=true
check_own_port "filebrowserquantum" || BAD=true
# its own login is the only one, nginx asks none. Its API, at its baseURL
if url=$(fbq_url); then
    check_login_asked "FileBrowser Quantum" "${url}api/resources" || BAD=true
else
    echo_warn "No valid FileBrowser Quantum port in $(_fbq_config)"
    BAD=true
fi
check_nginx --open "filebrowserquantum" || BAD=true

check_login_limit "FileBrowser Quantum" filebrowserquantum/api/auth/otp/generate || BAD=true

# their accounts could try the master's password there, where nginx's limit does not apply
port=$(grep -oP ':\K[0-9]+(?=/)' <<< "$url")
[[ -z $port || ! -f /install/.nginx.lock ]] || check_local_guard "FileBrowser Quantum" "$port" || BAD=true

evaluate_bad "filebrowserquantum"
