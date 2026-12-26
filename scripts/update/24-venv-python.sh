#!/bin/bash
# A Debian or Ubuntu release upgrade changes the system's Python, which no longer finds the packages in an app's venv:
# the app stops working. Makes those venvs again. Decluttarr and Dispatcharr do it in their upgrade, Medusa and Tautulli
# have no package in theirs

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python

# pip downloads and builds: longer than _limit_user_commands lets a user's command run
# shellcheck disable=SC2034 # read by the runuser it exports
user_limit=3600
broken=()
for app in bazarr calibreweb mylar sabnzbd sickchill sickgear; do
    # not when the admin runs the app on a Python of their own
    { [[ -f /install/.$app.lock ]] && systemctl show -p ExecStart --value "$app" | grep -qF "/opt/.venv/$app/"; } || continue
    [[ -d /opt/.venv/$app || -d /opt/.venv/$app.old ]] || continue
    if [[ $(stat -c %u "/opt/.venv/$app" 2> /dev/null) == 0 ]]; then
        # made by hand: box cannot repair it, and it may well work
        systemctl -q is-active "$app" || echo_warn "${app} does not run, and its Python environment /opt/.venv/${app} belongs to root: box can only repair one that belongs to the account ${app} runs as"
        continue
    fi
    python3_venv_ok "$app" || broken+=("$app")
done
((${#broken[@]})) || exit 0

apt_install python3-dev python3-venv
started=() rc=0
# a lost SSH session or a Ctrl-C would leave an app stopped
trap '' INT HUP TERM
for app in "${broken[@]}"; do
    echo_info "The Python environment of ${app} does not work with $(python3 --version), a distribution upgrade changes it: making it again"
    # enabled: it ran before the upgrade, and failed since
    ran=$(units_running "$app")
    start=$ran
    systemctl -q is-enabled "$app" 2> /dev/null && start=$app
    systemctl stop "$app" >> "$log" 2>&1
    if python3_venv_repair "$app"; then
        [[ -n $start ]] && started+=("$app")
        continue
    fi
    rc=1
    [[ -z $ran ]] || systemctl start "$app" >> "$log" 2>&1
    echo_error "The Python environment of ${app} could not be made again (see $log): it is as it was, ${app}'s settings and data untouched"
    case $app in
        mylar | sabnzbd) echo_info "Its latest release may support this Python:\nbox upgrade ${app}" ;;
        *) echo_info "Its latest release may support this Python. box remove keeps its settings unless you ask it to delete them:\nbox remove ${app}\nbox install ${app}" ;;
    esac
done

if ((${#started[@]})); then
    systemctl reset-failed "${started[@]}" 2> /dev/null
    systemctl start "${started[@]}" >> "$log" 2>&1
    mapfile -t down < <(units_stay_up "${started[@]}")
    if ((${#down[@]})); then
        echo_error "Their Python environment was made again, but these do not stay up: ${down[*]} (journalctl -u ${down[0]})"
        rc=1
    fi
    for app in "${started[@]}"; do
        [[ " ${down[*]} " == *" $app "* ]] || echo_success "${app} works again"
    done
fi
exit "$rc"
