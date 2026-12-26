#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/organizr
. /etc/swizzin/sources/functions/organizr

# Organizr has no service: nginx and PHP-FPM serve it.
require_nginx "Organizr" || BAD=true
check_nginx "organizr" || BAD=true
check_php_account organizr "Organizr" || BAD=true
# its database (user hashes, API keys) and config: neither nginx nor another account reads them
for f in /srv/organizr_db /srv/organizr/data/config/config.php; do
    for who in www-data nobody; do
        if _test_as "$who" -r "$f"; then
            echo_warn "$who can read $f: run box upgrade nginx"
            BAD=true
        fi
    done
done
# its setup page answers 200 too, and whoever runs it becomes the admin
organizr_setup_done || {
    echo_warn "Organizr's setup is not done: finish it on /organizr/"
    BAD=true
}

evaluate_bad "organizr"
