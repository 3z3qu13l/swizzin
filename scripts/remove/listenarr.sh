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
rm_if_exists "$(_listenarr_datadir)"
if [[ -f $listenarr_nginx_conf ]]; then
    rm -f "$listenarr_nginx_conf"
    nginx_reload
fi
swizdb clear listenarr/nginx-port
rm_if_exists /install/.listenarr.lock
