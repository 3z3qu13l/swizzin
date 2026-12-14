#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

check_service "emby-server" || BAD=true
check_port "emby" || BAD=true
check_port_curl "emby" || BAD=true
check_nginx --open "emby" || BAD=true

evaluate_bad "emby"
