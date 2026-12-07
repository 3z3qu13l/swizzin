#!/bin/bash
# Sportarr remover

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/sportarr
. /etc/swizzin/sources/functions/sportarr

remove_unit sportarr
rm -rf "$sportarr_dir" "${sportarr_dir}.new" "${sportarr_dir}.old"
rm_if_exists "$(_sportarr_datadir)"
if [[ -f /install/.nginx.lock ]]; then
    rm -f /etc/nginx/apps/sportarr.conf
    nginx_reload
fi
rm_if_exists /install/.sportarr.lock
