#!/bin/bash

if [ -f /install/.transmission.lock ]; then
    # Ubuntu 26.04+: the AppArmor profile blocks every user's folders
    if [[ -f /etc/apparmor.d/transmission ]]; then
        #shellcheck source=sources/functions/transmission
        . /etc/swizzin/sources/functions/transmission
        readarray -t dirs < <(for u in $(_get_user_list); do
            for key in download-dir incomplete-dir watch-dir; do transmission_setting "$u" "$key"; done
        done)
        _apparmor_transmission "${dirs[@]}"
    fi
fi
