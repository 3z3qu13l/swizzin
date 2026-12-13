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
rm_if_exists "$(_requestrr_confdir)"
if [[ -f /etc/nginx/apps/requestrr.conf ]]; then
    rm -f /etc/nginx/apps/requestrr.conf
    nginx_reload
fi
rm_if_exists /install/.requestrr.lock
