#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/servarr
. /etc/swizzin/sources/functions/servarr

check_service "lidarr" || BAD=true
check_nginx "lidarr" "" "$(servarr_owner lidarr)" || BAD=true
servarr_test_login "lidarr" || BAD=true

evaluate_bad "lidarr"
