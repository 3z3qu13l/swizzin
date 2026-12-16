#!/bin/bash
# Sportarr remover

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/sportarr
. /etc/swizzin/sources/functions/sportarr

remove_unit sportarr
rm -rf "$sportarr_dir" "${sportarr_dir}.new" "${sportarr_dir}.old"
# its database and settings stay unless the master asks; SPORTARR_PURGE=yes answers without a question
datadir=$(_sportarr_datadir)
if ask_purge sportarr "Delete Sportarr's database and settings in ${datadir}?"; then
    rm_as_user "$(_get_master_username)" "$datadir"
else
    echo_info "Sportarr's data stays in ${datadir}: a new install keeps its database, but writes a new config.xml (a new API key for the apps that use it)"
fi
if [[ -f /install/.nginx.lock ]]; then
    rm -f /etc/nginx/apps/sportarr.conf
    nginx_reload
fi
rm_if_exists /install/.sportarr.lock
