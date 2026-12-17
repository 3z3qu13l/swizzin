#!/bin/bash

if [ -f /install/.transmission.lock ]; then
    # Ubuntu 26.04+: the AppArmor profile blocks every user's folders
    if [[ -f /etc/apparmor.d/transmission ]]; then
        #shellcheck source=sources/functions/transmission
        . /etc/swizzin/sources/functions/transmission
        readarray -t users < <(_get_user_list)
        dirs=()
        for u in "${users[@]}"; do
            conf="/home/${u}/.config/transmission-daemon/settings.json"
            [[ -f $conf ]] || continue
            readarray -t user_dirs < <(runuser -u "$u" -- jq -r '(.["download-dir"] // .download_dir), (.["incomplete-dir"] // .incomplete_dir), (.["watch-dir"] // .watch_dir) | values' "$conf" 2> /dev/null)
            dirs+=("${user_dirs[@]}")
        done
        _apparmor_transmission "${dirs[@]}"
    fi
fi
