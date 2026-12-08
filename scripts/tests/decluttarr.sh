#!/usr/bin/env bash
# Decluttarr tests: no port or page of its own, its service only

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

check_service "decluttarr" || BAD=true

evaluate_bad "decluttarr"
