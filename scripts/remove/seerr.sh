#!/bin/bash
# Seerr remover

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/seerr
. /etc/swizzin/sources/functions/seerr

# the timer first, it would start its service again
systemctl disable -q --now seerr-setup.timer >> "$log" 2>&1
rm -f /etc/systemd/system/seerr-setup.timer
remove_unit seerr seerr-setup
rm_if_exists "$seerr_dir"
rm_if_exists "${seerr_dir}.new"
rm_if_exists "${seerr_dir}.old"
# the users, requests and settings stay unless the master asks; SEERR_PURGE=yes answers without a question
datadir=$(_seerr_datadir)
if [[ $SEERR_PURGE == yes ]] || { [[ -z $SEERR_PURGE ]] && ask "Delete Seerr's users, requests and settings in ${datadir}?" N; }; then
    rm_if_exists "$datadir"
else
    echo_info "Seerr's data stays in ${datadir}: a new install uses it again"
fi
if [[ -f $seerr_nginx_conf ]]; then
    rm -f "$seerr_nginx_conf"
    nginx_reload
fi
swizdb clear seerr/nginx-port
rm_if_exists /install/.seerr.lock
