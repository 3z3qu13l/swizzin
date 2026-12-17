#!/usr/bin/env bash
# Tautulli tests: its own login is the only one, nginx asks none

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/tautulli
. /etc/swizzin/sources/functions/tautulli

check_service "tautulli" || BAD=true
check_port_curl 8181 || BAD=true
# without a session it sends to its login page (303), at its http_root: tautulli behind nginx
root=$(sed -n 's/^http_root = //p' "$tautulli_config" 2> /dev/null | head -1)
check_login_asked "Tautulli" "$(local_base_url 8181 "$root")home" 303 || BAD=true
check_nginx --open "tautulli" || BAD=true

evaluate_bad "tautulli"
