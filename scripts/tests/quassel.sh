#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/quassel
. /etc/swizzin/sources/functions/quassel

check_service "quasselcore" || BAD=true
check_port "$(quassel_port)" || BAD=true
# until it is, the first client to connect sets it up and makes itself its admin
quassel_configured || {
    echo_warn "The Quassel core is not set up: whoever connects first becomes its admin. Run box remove quassel, then box install quassel"
    BAD=true
}
check_app_jail quassel "run box remove quassel (answer no: its settings stay), then box install quassel" || BAD=true

evaluate_bad "quassel"
