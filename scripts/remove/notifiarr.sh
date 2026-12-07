#!/bin/bash
# Notifiarr remover

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/notifiarr
. /etc/swizzin/sources/functions/notifiarr

conf=$(_notifiarr_conf)
remove_unit notifiarr
rm_if_exists "${notifiarr_bin%/*}"
rm_if_exists "${conf%/*}"
if [[ -f /etc/nginx/apps/notifiarr.conf ]]; then
    rm -f /etc/nginx/apps/notifiarr.conf
    nginx_reload
fi
rm_if_exists /install/.notifiarr.lock
