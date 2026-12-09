#!/bin/bash
# Bazarr's config folder (config.ini or config.yaml, with the Sonarr and Radarr API keys) was readable by every local
# account: it becomes its owner's only. Installs before December 2026 gave Bazarr no login: it gets the master's
dir=/opt/bazarr/data/config
[[ -f /install/.bazarr.lock && -d $dir && ! -L $dir ]] || exit 0
if [[ $(stat -c %a "$dir") != 700 ]]; then
    # as the owner, the account Bazarr runs as: root would follow a link put in place of the folder
    owner=$(stat -c %U "$dir")
    if [[ $owner == root ]] || ! runuser -u "$owner" -- chmod 700 "$dir" >> "$log" 2>&1; then
        echo_warn "${dir} stays readable by every local account (it has the Sonarr and Radarr API keys): run chmod 700 ${dir} as the account Bazarr runs as"
    fi
fi
#shellcheck source=sources/functions/bazarr
. /etc/swizzin/sources/functions/bazarr
# no config.yaml yet: Bazarr has not started since its install, the next box update sets the login
[[ -f $bazarr_config ]] || exit 0
bazarr_has_login && exit 0
master=$(_get_master_username)
echo_progress_start "Turning on Bazarr's login (the master's)"
if ! bazarr_set_login "$master" "$(_get_user_password "$master")" own; then
    echo_warn "Bazarr still has no login of its own (see $log): set one in its Settings > General"
fi
echo_progress_done
exit 0
