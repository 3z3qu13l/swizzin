#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/lounge
. /etc/swizzin/sources/functions/lounge

check_service "lounge" || BAD=true
check_port_curl "lounge" || BAD=true
check_login_guard "The Lounge" 9000 || BAD=true
# its login is asked in the page, over its WebSocket, not in HTTP: its setting is read instead. Public mode lets anyone
# in with no account
if _as_user lounge grep -qE '^[[:space:]]*public:[[:space:]]*true' "$lounge_home/config.js" 2> /dev/null; then
    echo_warn "The Lounge is in public mode: anyone can use it without an account. Set public: false in ${lounge_home}/config.js, then systemctl restart lounge"
    BAD=true
fi
check_nginx "irc" || BAD=true

evaluate_bad "lounge"
