#!/bin/bash
# Installs before December 2026 ran the Calibre content server without a login, and behind nginx with
# --enable-local-write: any local account, or the network without nginx, read the library, and behind nginx changed or
# deleted it. It gets the library user's login (--enable-auth), once (swizdb calibrecs/login-migrated), so that a login
# the admin turns off later is left off
unit=/etc/systemd/system/calibrecs.service
[[ -f /install/.calibrecs.lock && -f $unit ]] || exit 0
if swizdb get calibrecs/login-migrated > /dev/null 2>&1; then
    :
elif grep -q '^ExecStart=.* --enable-auth' "$unit"; then
    swizdb set calibrecs/login-migrated 1
else
    #shellcheck source=sources/functions/calibrecs
    . /etc/swizzin/sources/functions/calibrecs
    libuser=$(swizdb get calibre/library_user 2> /dev/null) || libuser=$(_get_master_username)
    echo_progress_start "Turning on the Calibre content server login (${libuser}'s)"
    if ! grep -q '^ExecStart=.* --port 8089 ' "$unit"; then
        echo_warn "The Calibre content server keeps no login: ${unit} was changed by hand, add --enable-auth --userdb=$(calibrecs_userdb "$libuser") to its ExecStart"
        swizdb set calibrecs/login-migrated 1
    elif calibrecs_set_login "$libuser" "$(_get_user_password "$libuser")"; then
        sed -i "/^ExecStart=/ s| --port 8089 | --port 8089 --enable-auth --userdb=$(calibrecs_userdb "$libuser") |" "$unit"
        swizdb set calibrecs/login-migrated 1
        systemctl daemon-reload
        systemctl try-restart calibrecs
    else
        echo_warn "The Calibre content server still has no login (see $log)"
    fi
    echo_progress_done
fi
# its login is basic behind nginx, which passes on its own, and local accounts no longer write without one
if [[ -f /install/.nginx.lock ]] && grep -q '^ExecStart=.* --enable-auth' "$unit" && ! grep -q '^ExecStart=.* --auth-mode basic' "$unit"; then
    bash /etc/swizzin/scripts/nginx/calibrecs.sh
    systemctl reload nginx
fi
exit 0
