#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

# Sessions go through SSH: no port or page of its own
check_service "x2goserver" || BAD=true

evaluate_bad "x2go"
