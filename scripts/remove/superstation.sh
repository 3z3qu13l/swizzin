#!/bin/bash
# Superstation IPTV remover; ffmpeg stays, other apps use it

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/superstation
. /etc/swizzin/sources/functions/superstation

remove_unit superstation
rm_if_exists "$superstation_dir"
rm_if_exists "${superstation_dir}.new"
rm_if_exists "${superstation_dir}.old"
# the profiles, lists and recordings stay unless the master asks; SUPERSTATION_PURGE=yes answers without a question
datadir=$(_superstation_datadir)
if ask_purge superstation "Delete Superstation's profiles, lists and recordings in ${datadir}?"; then
    rm_as_user "$(_get_master_username)" "$datadir" "$datadir".*.bak.tar
    rm -f "$superstation_password_file"
else
    echo_info "Superstation's data stays in ${datadir}: a new install uses it again"
fi
if [[ -f $superstation_nginx_conf ]]; then
    rm -f "$superstation_nginx_conf"
    nginx_reload
fi
swizdb clear superstation/nginx-port
rm_if_exists /install/.superstation.lock
