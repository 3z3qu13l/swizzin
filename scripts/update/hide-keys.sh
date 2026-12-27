#!/bin/bash
# The torrent clients, autobrr and qui: units written before unit_hide_keys get it from a drop-in, applied at their next
# start (no restart here, it would stop the downloads). rTorrent and FileBrowser Quantum have their own script

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

added=()
for unit in autobrr@ deluge-web@ deluged@ flood@ qbittorrent@ qui@ transmission@; do
    unit_dropin "$unit" keys 'InaccessiblePaths=.*/\.ssh' "$(unit_hide_keys %i)" && added+=("$unit")
done
((${#added[@]})) || exit 0
systemctl daemon-reload
echo_info "From their next start, ${added[*]} and the scripts they run can no longer use the user's SSH and GPG keys: systemctl restart <unit><user>. To allow a script that needs them (rsync, scp): systemctl edit <unit>, add [Service] and an empty InaccessiblePaths= line"
