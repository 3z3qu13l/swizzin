#!/bin/bash
# navidrome remover
# byte 2021 for Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

user=$(_get_master_username)
remove_app navidrome Navidrome "users, playlists and play counts" "/home/${user}/.config/navidrome" "$user" /opt/navidrome
