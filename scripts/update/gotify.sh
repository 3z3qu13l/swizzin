#!/bin/bash
# Gotify's unit written before SystemCallErrorNumber: without it, a call outside its SystemCallFilter kills Gotify
# instead of failing (any call newer than systemd 252, Debian 12). A drop-in adds it, applied at its next start. Never
# over a SystemCallErrorNumber= the admin set, in the unit or any drop-in of it
unit=/etc/systemd/system/gotify.service
if [[ -f /install/.gotify.lock && -f $unit ]] && grep -qs '^\s*SystemCallFilter\s*=' "$unit" &&
    ! grep -qs '^\s*SystemCallErrorNumber\s*=' "$unit" /etc/systemd/system/gotify.service.d/*.conf; then
    mkdir -p "${unit}.d"
    printf '%s\n' '[Service]' 'SystemCallErrorNumber=EPERM' > "${unit}.d/swizzin-syscall-errno.conf"
    systemctl daemon-reload
fi
