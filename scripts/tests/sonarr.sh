#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/servarr
. /etc/swizzin/sources/functions/servarr

check_service "sonarr" || BAD=true
check_nginx "sonarr" "" "$(servarr_owner sonarr)" || BAD=true
servarr_test_login "sonarr" || BAD=true

evaluate_bad "sonarr"
