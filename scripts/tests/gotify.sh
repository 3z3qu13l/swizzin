#!/usr/bin/env bash
# Gotify tests: _basetest cannot read its port from scripts/nginx/gotify.sh

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

check_service "gotify" || BAD=true
check_own_port "gotify" || BAD=true
check_nginx --open "gotify" || BAD=true

evaluate_bad "gotify"
