#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/jackett
. /etc/swizzin/sources/functions/jackett

# Jackett answers "400 Cookies required" to a client that does not send back its cookies.
check_service "jackett@$(_get_master_username)" || BAD=true
check_port_curl "jackett" "-b /dev/null" || BAD=true
# its admin password (the master's, set by the install), which other local accounts reach its port with: its API sends
# them to its login page. At its BasePathOverride: /jackett behind nginx
base=$(_as_user "$(_get_master_username)" jq -r '.BasePathOverride // empty' "$(jackett_config)" 2> /dev/null)
check_login_asked "Jackett" "$(local_base_url 9117 "$base")api/v2.0/server/config" login -b /dev/null || BAD=true
check_nginx "jackett" "-b /dev/null" || BAD=true

evaluate_bad "jackett"
