#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/jfago
. /etc/swizzin/sources/functions/jfago

check_service "jfago" || BAD=true
check_port "8056" || BAD=true
# its setup page only answers at the root, never under /jfa-go
if jfago_setup_done; then
    check_nginx --open "jfa-go" || BAD=true
else
    echo_info "jfa-go's setup is not done: not checking it through nginx"
fi

evaluate_bad "jfago"
