#!/bin/bash

# Installs made before Flood accounts were made at install left each Flood open to whichever local account made its
# account first, and with it the user's rTorrent
if [[ -f /install/.flood.lock ]]; then
    #shellcheck source=sources/functions/flood
    . /etc/swizzin/sources/functions/flood
    for u in $(_get_user_list); do
        systemctl -q is-enabled flood@"$u" 2> /dev/null && ! flood_has_account "$u" || continue
        echo_progress_start "Making the Flood account of $u"
        active=$(systemctl is-active flood@"$u")
        if flood_register "$u"; then
            echo_progress_done
        else
            echo_progress_done "Not made (see $log): Flood of $u is stopped, start it and make its account on Flood's page before anyone else"
        fi
        [[ $active == active ]] || systemctl stop flood@"$u"
    done
fi
