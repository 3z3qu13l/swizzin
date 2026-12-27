#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/jfago
. /etc/swizzin/sources/functions/jfago

check_service "jfago" || BAD=true
check_port "8056" || BAD=true
# its setup page asks no login
check_local_guard "jfa-go" 8056 || BAD=true
# its setup page only answers at the root, never under /jfa-go
if jfago_setup_done; then
    # its own login is the only one, nginx asks none. Its API, at its url_base
    check_login_asked "jfa-go" "$(local_base_url 8056 "$(_read_owned "$jfago_config" | crudini --get - ui url_base 2> /dev/null)")users" || BAD=true
    check_nginx --open "jfa-go" || BAD=true
    check_login_limit -H $'Authorization:\tBasic eDp4' "jfa-go" jfa-go/token/login jfa-go/my/token/login || BAD=true
else
    echo_warn "jfa-go's setup is not done, so its login and nginx page are not checked: finish its setup page on port 8056, through ssh -L 8056:127.0.0.1:8056 as the master"
fi

evaluate_bad "jfago"
