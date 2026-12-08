#!/bin/bash
# Bazarr's config folder (config.ini or config.yaml, with the Sonarr and Radarr API keys) was readable by every local
# account: it becomes its owner's only
dir=/opt/bazarr/data/config
[[ -f /install/.bazarr.lock && -d $dir && ! -L $dir ]] || exit 0
[[ $(stat -c %a "$dir") == 700 ]] && exit 0
# as the owner, the account Bazarr runs as: root would follow a link put in place of the folder
owner=$(stat -c %U "$dir")
if [[ $owner == root ]] || ! runuser -u "$owner" -- chmod 700 "$dir" >> "$log" 2>&1; then
    echo_warn "${dir} stays readable by every local account (it has the Sonarr and Radarr API keys): run chmod 700 ${dir} as the account Bazarr runs as"
fi
exit 0
