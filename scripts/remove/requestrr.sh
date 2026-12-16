#!/bin/bash
# Requestrr remover

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/requestrr
. /etc/swizzin/sources/functions/requestrr

remove_unit requestrr
rm_if_exists "$requestrr_dir"
rm_if_exists "${requestrr_dir}.old"
rm_if_exists "${requestrr_dir}.new"
# its settings stay unless the master asks; REQUESTRR_PURGE=yes answers without a question
confdir=$(_requestrr_confdir)
if ask_purge requestrr "Delete Requestrr's settings in ${confdir}?"; then
    rm_as_user "$(_get_master_username)" "$confdir"
else
    echo_info "Requestrr's settings stay in ${confdir}: a new install uses them again"
fi
if [[ -f /etc/nginx/apps/requestrr.conf ]]; then
    rm -f /etc/nginx/apps/requestrr.conf
    nginx_reload
fi
rm_if_exists /install/.requestrr.lock
