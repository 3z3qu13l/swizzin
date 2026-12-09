#!/bin/bash
# Installs made before December 2026 left the *arr apps' own login off (AuthenticationMethod None): behind nginx any
# local account reached them on 127.0.0.1 without the site password, without nginx so did the network. They get the
# master's login (Forms)
#shellcheck source=sources/functions/servarr
. /etc/swizzin/sources/functions/servarr
master=$(_get_master_username)
for app in sonarr radarr lidarr prowlarr; do
    [[ -f /install/.${app}.lock ]] || continue
    owner=$(servarr_owner "$app")
    xml="/home/${owner}/.config/${app^}/config.xml"
    # only the value swizzin wrote, or the app's default: a login the admin chose is left alone
    (cd / && runuser -u "$owner" -- grep -qs '<AuthenticationMethod>None</AuthenticationMethod>' "$xml") || continue
    # the login is written with python3, which the installs before December 2026 did not ask for
    command -v python3 > /dev/null || apt_install python3
    # checked before the app stops, so that it is not restarted for nothing
    pass=$(_get_user_password "$master")
    if [[ -z $pass ]] || ! servarr_login_ready "$app"; then
        echo_warn "${app^} still has no login of its own: no password for ${master}, or no database yet (see $log). Set one in its Settings > General"
        continue
    fi
    echo_progress_start "Turning on the login of ${app^} (the master's)"
    servarr_login_on "$app" "$master" "$pass" || echo_warn "${app^} still has no login of its own (see $log): set one in its Settings > General"
    echo_progress_done
done
exit 0
