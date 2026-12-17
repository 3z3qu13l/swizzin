#!/usr/bin/env bash
# Webmin tests: its own HTTPS port, on 127.0.0.1 behind nginx with the site password in front of its own login

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

check_service "webmin" || BAD=true
check_port 10000 || BAD=true
# its own login, behind nginx and on its own HTTPS port without it (any account with sudo logs in as root): a page
# asked without a session answers 200 with the login form. Its certificate is self-signed
check_login_form "Webmin" "https://127.0.0.1:10000/sysinfo.cgi" 'session_login.cgi' -k || BAD=true
check_nginx "webmin/" || BAD=true

evaluate_bad "webmin"
