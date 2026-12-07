#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

# nginx serves it at /shell/, not /shellinabox
check_service "shellinabox" || BAD=true
check_port "shellinabox" || BAD=true
check_nginx "shell/" || BAD=true

evaluate_bad "shellinabox"
