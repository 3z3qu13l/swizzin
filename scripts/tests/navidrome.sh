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

check_login_limit "Navidrome" navidrome/auth/login || BAD=true

# it counts the tries by the address nginx sends, which another account could make up on its port
if [[ -n $url ]]; then
    check_login_guard "Navidrome" "$(_user_conf_port "$(_get_master_username)" "$(navidrome_dir)/navidrome.toml" Port)" || BAD=true
fi

evaluate_bad "navidrome"
