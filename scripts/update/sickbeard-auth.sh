#!/bin/bash
# Installs before December 2026 gave Medusa, SickChill and SickGear no login: any local account, or the network without
# nginx, used them and read their indexer and download client credentials. They get the master's, once per app (swizdb
# <app>/login-migrated), so that a login the admin turns off later is left off
#shellcheck source=sources/functions/sickbeard
. /etc/swizzin/sources/functions/sickbeard
master=$(_get_master_username)
for app in medusa sickchill sickgear; do
    [[ -f /install/.${app}.lock && -f /opt/${app}/config.ini ]] || continue
    swizdb get "$app/login-migrated" > /dev/null 2>&1 && continue
    if sickbeard_has_login "$app"; then
        swizdb set "$app/login-migrated" 1
        continue
    fi
    echo_progress_start "Turning on the ${app^} login (the master's)"
    if sickbeard_set_login "$app" "$master" "$(_get_user_password "$master")"; then
        swizdb set "$app/login-migrated" 1
    else
        echo_warn "${app^} still has no login of its own (see $log): set one in its Settings > General > Interface"
    fi
    echo_progress_done
done
exit 0
