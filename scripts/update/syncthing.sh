#!/bin/bash
# Gives Syncthing's web page a login

[[ -f /install/.syncthing.lock ]] || exit 0
#shellcheck source=sources/functions/syncthing
. /etc/swizzin/sources/functions/syncthing

# Installs made before December 2026 left the web page without a login: any local account reached 127.0.0.1:8384. Done
# once (swizdb syncthing/login-migrated), so that a login the admin turns off later is left off
master=$(_get_master_username)
swizdb get syncthing/login-migrated > /dev/null 2>&1 && exit 0
if syncthing_has_login "$master"; then
    swizdb set syncthing/login-migrated 1
else
    echo_progress_start "Giving Syncthing's web page the master's login"
    if syncthing_set_login "$master" "$(_get_user_password "$master")"; then
        swizdb set syncthing/login-migrated 1
        echo_progress_done
    else
        echo_warn "Syncthing's web page still has no login (see $log): set one in its Settings > GUI, or run box upgrade syncthing if it is older than 1.20"
    fi
fi
exit 0
