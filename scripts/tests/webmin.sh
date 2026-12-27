#!/usr/bin/env bash
# Webmin tests: its own HTTPS port, on 127.0.0.1 behind nginx with the site password in front of its own login

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/webmin
. /etc/swizzin/sources/functions/webmin

check_service "webmin" || BAD=true
url=$(webmin_url)
check_port "$(grep -oE '[0-9]+/$' <<< "$url" | tr -d /)" || BAD=true
# its own login, behind nginx and on its own HTTPS port without it (any account with sudo logs in as root): a page
# asked without a session answers 200 with the login form. Its certificate is self-signed
check_login_form "Webmin" "${url}sysinfo.cgi" 'name="pass"' -k || BAD=true
check_nginx "webmin/" || BAD=true

evaluate_bad "webmin"
