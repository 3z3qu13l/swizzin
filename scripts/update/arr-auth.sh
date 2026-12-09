#!/bin/bash
# Installs made before December 2026 left the *arr apps' own login off (AuthenticationMethod None): behind nginx any
# local account reached them on 127.0.0.1 without the site password, without nginx so did the network. They get the
# master's login (Forms) behind nginx, the owner's without. Done once per app (swizdb <app>/login-migrated): a login the
# admin turns off later is left off
#shellcheck source=sources/functions/servarr
. /etc/swizzin/sources/functions/servarr
for app in sonarr radarr lidarr prowlarr; do
    [[ -f /install/.${app}.lock ]] || continue
    swizdb get "$app/login-migrated" > /dev/null 2>&1 && continue
    servarr_config "$app" > /dev/null || continue
    # only the value swizzin wrote, or the app's default: a login the admin chose is left alone
    if [[ $(servarr_login_method "$app") != None ]]; then
        swizdb set "$app/login-migrated" 1
        continue
    fi
    # the login is written with python3, which the installs before December 2026 did not ask for
    command -v python3 > /dev/null || apt_install python3
    login=$(servarr_login_user "$app")
    # checked before the app stops, so that it is not restarted for nothing
    pass=$(_get_user_password "$login")
    if [[ -z $pass ]] || ! servarr_login_ready "$app"; then
        echo_warn "${app^} still has no login of its own: no password for ${login}, or no database yet (see $log). Set one in its Settings > General"
        continue
    fi
    echo_progress_start "Turning on the login of ${app^} (${login}'s)"
    if servarr_login_on "$app" "$login" "$pass"; then
        swizdb set "$app/login-migrated" 1
    else
        echo_warn "${app^} still has no login of its own (see $log): set one in its Settings > General"
    fi
    echo_progress_done
done
exit 0
