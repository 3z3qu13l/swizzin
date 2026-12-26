#!/usr/bin/env bash
# Requestrr's port is in its unit, not in its nginx script

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/requestrr
. /etc/swizzin/sources/functions/requestrr

check_service "requestrr" || BAD=true
echo_log_only "Checking if Requestrr answers on $(_requestrr_url)"
curl -sSf --connect-timeout 10 --max-time 30 "$(_requestrr_url)/api/auth/registration" -o /dev/null >> "$log" 2>&1 || {
    echo_warn "Querying $(_requestrr_url) failed"
    BAD=true
}
check_nginx --open "requestrr/" || BAD=true
# their accounts could try the master's password there, where nginx's limit does not apply
[[ ! -f /install/.nginx.lock ]] || check_local_guard "Requestrr" "$(requestrr_port)" || BAD=true
check_login_limit "Requestrr" requestrr/api/auth/login{,/} || BAD=true
# nginx asks no password for Requestrr: its own login is the only one
if runuser -u "$(_get_master_username)" -- jq -e '.DisableAuthentication == true' "$(_requestrr_confdir)/settings.json" > /dev/null 2>&1; then
    echo_warn "Requestrr's login is disabled: anyone can open it and read your Discord token and API keys. Untick \"Disable web portal authentication\" in its settings"
    BAD=true
fi

evaluate_bad "requestrr"
