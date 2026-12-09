#!/bin/bash
# Syncthing's "stable" apt channel stopped at v1: move to "stable-v2", with a unit v2 can start.
# From then on, apt installs v2 with the next upgrade, box upgrade syncthing or apt upgrade. Also gives its web page a login

[[ -f /install/.syncthing.lock ]] || exit 0
#shellcheck source=sources/functions/syncthing
. /etc/swizzin/sources/functions/syncthing

if ! grep -qs 'syncthing stable-v2' "$syncthing_list" || [[ ! -f $syncthing_pref ]]; then
    echo_progress_start "Moving Syncthing to its v2 apt channel"
    if syncthing_apt_source; then
        echo_progress_done
    else
        echo_warn "Syncthing stays on its v1 apt channel. Run \`box update\` again later to retry"
    fi
fi

if grep -qs -- ' -no-browser' "$syncthing_unit"; then
    if ! grep -qx "$syncthing_v1_exec" "$syncthing_unit"; then
        echo_warn "${syncthing_unit} was edited by hand: Syncthing v2 needs double-dash options (syncthing serve --no-browser --no-restart), convert yours before upgrading"
    # "serve" came with Syncthing 1.15: an older one keeps its unit until box upgrade syncthing
    elif /usr/bin/syncthing serve --help > /dev/null 2>&1; then
        echo_progress_start "Updating the Syncthing service for v2"
        syncthing_write_unit
        # the running v1 also starts with the new options: restart it so a mistake shows now
        systemctl try-restart 'syncthing@*' >> "$log" 2>&1
        echo_progress_done
    fi
fi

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
