#!/bin/bash
# navidrome remover
# byte 2021 for Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

user="$(_get_master_username)"

function _remove_navidrome() {
    remove_unit navidrome

    rm_if_exists /opt/navidrome /opt/navidrome.old /opt/navidrome.new
    # its users, playlists and play counts stay unless the master asks; NAVIDROME_PURGE=yes answers without a question
    if ask_purge navidrome "Delete Navidrome's users, playlists and play counts in /home/${user}/.config/navidrome?"; then
        rm_as_user "$user" "/home/${user}/.config/navidrome"
    else
        echo_info "Navidrome's data stays in /home/${user}/.config/navidrome: a new install uses it again"
    fi

    if [[ -f /install/.nginx.lock ]]; then
        rm_if_exists /etc/nginx/apps/navidrome.conf
        systemctl reload -q nginx &>> "${log}"
    fi

    rm_if_exists /install/.navidrome.lock
}

_remove_navidrome
