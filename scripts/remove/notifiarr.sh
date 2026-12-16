#!/bin/bash
# Notifiarr remover

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/notifiarr
. /etc/swizzin/sources/functions/notifiarr

conf=$(_notifiarr_conf)
remove_unit notifiarr
rm_if_exists "${notifiarr_bin%/*}"
# its settings stay unless the master asks; NOTIFIARR_PURGE=yes answers without a question
if ask_purge notifiarr "Delete Notifiarr's settings in ${conf%/*}?"; then
    rm_as_user "$(_get_master_username)" "${conf%/*}"
else
    echo_info "Notifiarr's settings stay in ${conf%/*}: a new install uses them again"
fi
if [[ -f /etc/nginx/apps/notifiarr.conf ]]; then
    rm -f /etc/nginx/apps/notifiarr.conf
    nginx_reload
fi
rm_if_exists /install/.notifiarr.lock
