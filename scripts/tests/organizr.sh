#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/organizr
. /etc/swizzin/sources/functions/organizr

# Organizr has no service: nginx and PHP-FPM serve it.
require_nginx "Organizr" || BAD=true
check_nginx "organizr" || BAD=true
# its setup page answers 200 too, and whoever runs it becomes the admin
organizr_setup_done || {
    echo_warn "Organizr's setup is not done: finish it on /organizr/"
    BAD=true
}

evaluate_bad "organizr"
