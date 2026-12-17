#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/navidrome
. /etc/swizzin/sources/functions/navidrome

check_service "navidrome" || BAD=true
check_own_port "navidrome" || BAD=true
# its own login is the only one once it has an admin, nginx then asks none. Its API, at its BaseUrl
if url=$(navidrome_url); then
    check_login_asked "Navidrome" "$url/api/user" || BAD=true
else
    echo_warn "No valid Navidrome Port in $(navidrome_dir)/navidrome.toml"
    BAD=true
fi
check_nginx --open "navidrome" || BAD=true

evaluate_bad "navidrome"
