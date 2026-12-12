#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/servarr
. /etc/swizzin/sources/functions/servarr

check_service "radarr" || BAD=true
check_nginx "radarr" "" "$(servarr_owner radarr)" || BAD=true
servarr_test_login "radarr" || BAD=true

evaluate_bad "radarr"
