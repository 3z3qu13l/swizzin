#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

# Organizr has no service: nginx and PHP-FPM serve it.
check_nginx "organizr" || BAD=true

evaluate_bad "organizr"
