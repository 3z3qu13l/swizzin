#!/bin/bash
# Gotify's unit written before SystemCallErrorNumber: without it, a call outside its SystemCallFilter kills Gotify
# instead of failing (any call newer than systemd 252, Debian 12)

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

if [[ -f /install/.gotify.lock ]] && grep -qs '^\s*SystemCallFilter\s*=' /etc/systemd/system/gotify.service &&
    unit_dropin gotify syscall-errno SystemCallErrorNumber SystemCallErrorNumber=EPERM; then
    systemctl daemon-reload
fi
