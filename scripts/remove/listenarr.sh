#!/bin/bash
# Listenarr remover

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/listenarr
. /etc/swizzin/sources/functions/listenarr

remove_unit listenarr
rm_if_exists "$listenarr_dir"
rm_if_exists "${listenarr_dir}.new"
rm_if_exists "${listenarr_dir}.old"
# its library, database and settings stay unless the master asks; LISTENARR_PURGE=yes answers without a question
datadir=$(_listenarr_datadir)
if ask_purge listenarr "Delete Listenarr's library, database and settings in ${datadir}?"; then
    rm_as_user "$(_get_master_username)" "$datadir"
else
    echo_info "Listenarr's data stays in ${datadir}: a new install uses it again"
fi
if [[ -f $listenarr_nginx_conf ]]; then
    rm -f "$listenarr_nginx_conf"
    nginx_reload
fi
swizdb clear listenarr/nginx-port
rm_if_exists /install/.listenarr.lock
