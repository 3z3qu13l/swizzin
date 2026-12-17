#!/bin/bash
# Kavita remover

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

remove_unit kavita
# the download folder of an upgrade whose old release could not be put back
rm_if_exists /opt/kavita.swizzin.*
# its database, covers and settings in /opt/kavita/config stay unless the master asks; KAVITA_PURGE=yes answers without
# a question. config is the master's, the release files root's (the master's before an upgrade): each goes as its
# owner, config stays for the install to reuse
if ask_purge kavita "Delete Kavita's database, covers and settings in /opt/kavita/config?"; then
    [[ -d /opt/kavita/config && ! -L /opt/kavita/config ]] && rm_as_user "$(_get_master_username)" /opt/kavita/config
    rm_owned_dir /opt/kavita
elif [[ -d /opt/kavita ]]; then
    _as_user "$(stat -c %U /opt/kavita)" find /opt/kavita -mindepth 1 -maxdepth 1 ! -name config -exec rm -rf {} + 2>> "$log"
    echo_info "Kavita's data stays in /opt/kavita/config: a new install uses it again"
fi
if [[ -f /install/.nginx.lock ]]; then
    rm_if_exists /etc/nginx/apps/kavita.conf
    systemctl reload nginx
fi
rm_if_exists /install/.kavita.lock
