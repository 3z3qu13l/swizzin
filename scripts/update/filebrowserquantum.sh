#!/bin/bash
# FileBrowser Quantum's unit written before it had a /tmp of its own and hid the user's keys: a drop-in adds both, applied at its next start (no
# restart here, it would cut an upload). Never over a PrivateTmp= the admin set, in the unit or any drop-in of it; an
# InaccessiblePaths= of theirs is a list, which this one adds to. 10-: read before the override.conf of systemctl edit

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/filebrowserquantum
. /etc/swizzin/sources/functions/filebrowserquantum

unit=/etc/systemd/system/filebrowserquantum.service
if [[ -f /install/.filebrowserquantum.lock && -f $unit ]] &&
    ! grep -qs '^\s*InaccessiblePaths\s*=.*/\.ssh' "$unit" "${unit}.d"/*.conf; then
    settings=$(echo PrivateTmp=yes && unit_hide_keys "$(_get_master_username)")
    grep -qs '^\s*PrivateTmp\s*=' "$unit" "${unit}.d"/*.conf && settings=$(grep -v '^PrivateTmp=' <<< "$settings")
    mkdir -p "${unit}.d"
    printf '%s\n' '[Service]' "$settings" > "${unit}.d/10-swizzin-private.conf"
    systemctl daemon-reload
fi
