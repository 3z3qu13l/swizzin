#!/bin/bash

if [[ -f /install/.swizdash.lock ]]; then
    #shellcheck source=sources/functions/swizdash
    . /etc/swizzin/sources/functions/swizdash
    #shellcheck source=sources/functions/utils
    . /etc/swizzin/sources/functions/utils
    unit=/etc/systemd/system/swizdash.service
    # box upgrade swizdash leaves the units alone while the pin is unchanged: this line is the newest unit's
    if ! grep -qx 'SystemCallErrorNumber=EPERM' "$unit" 2> /dev/null; then
        echo_progress_start "Writing swizdash's unit with its stricter sandbox"
        old=$(mktemp) && tmp_cleanup_add "$old"
        if [[ -n $old ]] && ! cp -p "$unit" "$old"; then
            rm -f "$old"
            old=""
        fi
        swizdash_units
        systemctl daemon-reload
        systemctl try-restart swizdash
        if systemctl -q is-active swizdash.socket && ! _swizdash_answers; then
            # its previous unit is put back. A service that kept failing also leaves its socket failed
            # (start limit): both are reset and the socket started again, then checked
            if [[ -n $old ]] && cp -p "$old" "$unit"; then
                systemctl daemon-reload
                systemctl reset-failed swizdash.socket swizdash > /dev/null 2>&1
                systemctl start swizdash.socket
                systemctl try-restart swizdash
                if _swizdash_answers; then
                    echo_warn "swizdash did not answer with its stricter sandbox, its previous unit is back: journalctl -u swizdash"
                else
                    echo_error "swizdash does not answer with its previous unit either: journalctl -u swizdash"
                fi
            else
                echo_warn "swizdash does not answer with its new sandbox: journalctl -u swizdash"
            fi
        fi
        rm -f "$old"
        echo_progress_done
    fi
fi
