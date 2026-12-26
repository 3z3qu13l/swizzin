#!/bin/bash
# FileBrowser Quantum remover

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

user=$(_get_master_username)
remove_app filebrowserquantum "FileBrowser Quantum" "users, shares and settings" "/home/${user}/.config/filebrowserquantum" "$user" \
    /opt/filebrowserquantum
