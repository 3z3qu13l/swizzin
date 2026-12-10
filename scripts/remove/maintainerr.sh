#!/bin/bash
# Maintainerr remover

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/maintainerr
. /etc/swizzin/sources/functions/maintainerr

remove_unit maintainerr
rm_if_exists "$maintainerr_dir"
rm_if_exists "${maintainerr_dir}.new"
rm_if_exists "${maintainerr_dir}.old"
rm -f "$maintainerr_tmpfiles"
rm_if_exists "${maintainerr_socket%/*}"
# the rules, collections and settings stay unless the master asks; MAINTAINERR_PURGE=yes answers without a question
datadir=$(_maintainerr_datadir)
if [[ $MAINTAINERR_PURGE == yes ]] || { [[ -z $MAINTAINERR_PURGE ]] && ask "Delete Maintainerr's rules, collections and settings in ${datadir}?" N; }; then
    rm_as_user "$(_get_master_username)" "$datadir"
else
    echo_info "Maintainerr's data stays in ${datadir}: a new install uses it again"
fi
if [[ -f /etc/nginx/apps/maintainerr.conf ]]; then
    rm -f /etc/nginx/apps/maintainerr.conf
    nginx_reload
fi
rm_if_exists /install/.maintainerr.lock
