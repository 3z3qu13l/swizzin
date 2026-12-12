#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/servarr
. /etc/swizzin/sources/functions/servarr

check_service "prowlarr" || BAD=true
check_nginx "prowlarr" "" "$(servarr_owner prowlarr)" || BAD=true
servarr_test_login "prowlarr" || BAD=true

evaluate_bad "prowlarr"
