#!/bin/bash
# FileBrowser Quantum remover

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

user=$(_get_master_username)
remove_unit filebrowserquantum
rm_if_exists /opt/filebrowserquantum
_as_user "$user" rm -rf "/home/${user}/.config/filebrowserquantum" 2>> "$log"
if [[ -f /install/.nginx.lock ]]; then
    rm_if_exists /etc/nginx/apps/filebrowserquantum.conf
    systemctl reload nginx
fi
rm_if_exists /install/.filebrowserquantum.lock
