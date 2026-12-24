#!/bin/bash
# FileBrowser Quantum remover

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

user=$(_get_master_username)
rm_if_exists /etc/systemd/system/filebrowserquantum.service.d/10-swizzin-private.conf
remove_unit filebrowserquantum
rm_if_exists /opt/filebrowserquantum /opt/filebrowserquantum.old /opt/filebrowserquantum.new
# its users, shares and settings stay unless the master asks; FILEBROWSERQUANTUM_PURGE=yes answers without a question
if ask_purge filebrowserquantum "Delete FileBrowser Quantum's users, shares and settings in /home/${user}/.config/filebrowserquantum?"; then
    rm_as_user "$user" "/home/${user}/.config/filebrowserquantum"
else
    echo_info "FileBrowser Quantum's data stays in /home/${user}/.config/filebrowserquantum: a new install uses its database again"
fi
if [[ -f /install/.nginx.lock ]]; then
    rm_if_exists /etc/nginx/apps/filebrowserquantum.conf
    systemctl reload nginx
fi
rm_if_exists /install/.filebrowserquantum.lock
