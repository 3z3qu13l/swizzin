#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

echo_log_only "Checking nginx config"
nginx -t > /dev/null 2>&1 || {
    nginx -t
    echo_warn "nginx config is invalid"
    BAD="true"
}

check_service "nginx" || BAD="true"
check_port "443" || BAD="true"

# fail2ban skips a jail it cannot read, and starts without it. One the admin turned off is theirs to choose
if systemctl -q is-active fail2ban && ! grep -qsiE '^\s*enabled\s*=\s*(false|no|off|0)\s*$' /etc/fail2ban/jail.local /etc/fail2ban/jail.d/*.local; then
    for jail in nginx-http-auth swizzin-refused swizzin-site6 swizzin-refused6; do
        fail2ban-client status "$jail" > /dev/null 2>&1 && continue
        echo_warn "fail2ban runs without its jail ${jail}, which bans who guesses passwords: run box update, then check /var/log/fail2ban.log"
        BAD="true"
    done
fi

evaluate_bad "nginx"
