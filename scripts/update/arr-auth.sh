#!/bin/bash
# Behind nginx, installs made before December 2026 turned the *arr apps' own login off (AuthenticationMethod None):
# any local account reached them on 127.0.0.1 without the site password. They get the master's login (Forms)
[[ -f /install/.nginx.lock ]] || exit 0
#shellcheck source=sources/functions/servarr
. /etc/swizzin/sources/functions/servarr
master=$(_get_master_username)
for app in sonarr radarr lidarr prowlarr; do
    [[ -f /install/.${app}.lock ]] || continue
    owner=$(servarr_owner "$app")
    xml="/home/${owner}/.config/${app^}/config.xml"
    # only the value swizzin wrote: a login the admin chose is left alone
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
    active=$(systemctl is-active "$app")
    [[ $active == active ]] && systemctl stop "$app"
    if servarr_set_login "$app" "$master" "$pass"; then
        (cd / && runuser -u "$owner" -- sed -i -e 's#<AuthenticationMethod>None</AuthenticationMethod>#<AuthenticationMethod>Forms</AuthenticationMethod>#' \
            -e '/<AuthenticationRequired[ >/]/d' -e 's#^</Config>#  <AuthenticationRequired>Enabled</AuthenticationRequired>\n</Config>#' "$xml")
    else
        echo_warn "${app^} still has no login of its own (see $log): set one in its Settings > General"
    fi
    echo_progress_done
    [[ $active == active ]] && systemctl start "$app"
done
exit 0
