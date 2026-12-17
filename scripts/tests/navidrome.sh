#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/navidrome
. /etc/swizzin/sources/functions/navidrome

check_service "navidrome" || BAD=true
check_own_port "navidrome" || BAD=true
# its own login is the only one once it has an admin, nginx then asks none. Its API, at its BaseUrl
user=$(_get_master_username)
toml="$(navidrome_dir)/navidrome.toml"
if port=$(_user_conf_port "$user" "$toml" Port); then
    base=$(_as_user "$user" sed -rn 's|^BaseUrl = "(.*)"|\1|p' "$toml")
    check_login_asked "Navidrome" "$(local_url "$port" "$base")api/user" || BAD=true
else
    echo_warn "No valid Navidrome Port in $toml"
    BAD=true
fi
check_nginx --open "navidrome" || BAD=true

evaluate_bad "navidrome"
