#!/bin/bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/syncthing
. /etc/swizzin/sources/functions/syncthing

# loaded instances, plus enabled ones that are not loaded
mapfile -t units < <({
    systemctl list-units 'syncthing@*' --all --plain --no-legend | awk '{print $1}'
    find /etc/systemd/system -path '*.wants/syncthing@*.service' -printf '%f\n'
} | sed 's/\.service$//' | sort -u)
users=("${units[@]#syncthing@}")
# the keys, settings and index of the users it ran for stay unless the master asks; SYNCTHING_PURGE=yes answers without
# a question. Their synced folders always stay
purge=''
((${#users[@]})) && ask_purge syncthing "Delete the Syncthing keys, settings and index of ${users[*]} in ~/.local/state/syncthing and ~/.config/syncthing?" && purge=1
remove_unit syncthing@ "${units[@]}"
apt_remove --purge syncthing
apt_repo_remove syncthing "$syncthing_keyring" "$syncthing_list"
if [[ -n $purge ]]; then
    for u in "${users[@]}"; do
        id -u "$u" > /dev/null 2>&1 && rm_as_user "$u" "/home/$u/.local/state/syncthing" "/home/$u/.config/syncthing"
    done
elif ((${#users[@]})); then
    echo_info "The Syncthing keys and settings stay in ~/.local/state/syncthing and ~/.config/syncthing: a new install uses them again"
fi
nginx_app_remove syncthing
rm -f /install/.syncthing.lock
