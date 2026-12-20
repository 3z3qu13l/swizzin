#!/bin/bash

if [[ -f /install/.swizdash.lock ]]; then
    #shellcheck source=sources/functions/swizdash
    . /etc/swizzin/sources/functions/swizdash
    #shellcheck source=sources/functions/utils
    . /etc/swizzin/sources/functions/utils
    # box upgrade swizdash leaves the units alone while the pin is unchanged: this line is the newest unit's
    if ! grep -qx 'SystemCallFilter=@system-service quotactl quotactl_fd' /etc/systemd/system/swizdash.service 2> /dev/null; then
        echo_progress_start "Writing swizdash's unit with its stricter sandbox"
        swizdash_units
        systemctl daemon-reload
        systemctl try-restart swizdash
        if systemctl -q is-active swizdash.socket && ! _swizdash_answers; then
            echo_warn "swizdash does not answer with its new sandbox: journalctl -u swizdash"
        fi
        echo_progress_done
    fi
fi
