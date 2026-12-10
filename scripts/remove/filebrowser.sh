#!/usr/bin/env bash
#
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

username="$(cut -d: -f1 < /root/.master.info)"
#
function remove_filebrowser() {
    remove_unit filebrowser
    #
    kill -9 $(ps xU ${username} | grep "/home/${username}/bin/filebrowser -d /home/${username}/.config/Filebrowser/filebrowser.db$" | awk '{print $1}') > /dev/null 2>&1
    #
    # CHANGELOG.md: earlier installs unpacked it next to the binary
    rm_as_user "${username}" "/home/${username}/bin/filebrowser" "/home/${username}/bin/CHANGELOG.md" "/home/${username}/.config/Filebrowser"
    #
    if [[ -f /install/.nginx.lock ]]; then
        rm -f "/etc/nginx/apps/filebrowser.conf"
        systemctl reload nginx
    fi
    #
    rm -f "/install/.filebrowser.lock"
}

remove_filebrowser
