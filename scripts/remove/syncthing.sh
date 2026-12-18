#!/bin/bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/syncthing
. /etc/swizzin/sources/functions/syncthing

# loaded instances, plus enabled ones that are not loaded
users=()
for unit in $( (
    systemctl list-units 'syncthing@*' --all --plain --no-legend | awk '{print $1}'
    find /etc/systemd/system -path '*.wants/syncthing@*.service' -printf '%f\n'
) | sort -u); do
    systemctl disable -q --now "$unit" >> "$log" 2>&1
    u=${unit#syncthing@}
    users+=("${u%.service}")
done
apt_remove --purge syncthing
rm -f "$syncthing_unit"
systemctl daemon-reload
rm -f "$syncthing_list" /etc/apt/preferences.d/swizzin-syncthing "$syncthing_keyring"
# the keys, settings and index of the users it ran for stay unless the master asks; SYNCTHING_PURGE=yes answers without
# a question. Their synced folders always stay
if ((${#users[@]})) && ask_purge syncthing "Delete the Syncthing keys, settings and index of ${users[*]} in ~/.local/state/syncthing and ~/.config/syncthing?"; then
    for u in "${users[@]}"; do
        id -u "$u" > /dev/null 2>&1 && rm_as_user "$u" "/home/$u/.local/state/syncthing" "/home/$u/.config/syncthing"
    done
elif ((${#users[@]})); then
    echo_info "The Syncthing keys and settings stay in ~/.local/state/syncthing and ~/.config/syncthing: a new install uses them again"
fi
rm -f /etc/nginx/apps/syncthing.conf
nginx_reload
rm -f /install/.syncthing.lock
