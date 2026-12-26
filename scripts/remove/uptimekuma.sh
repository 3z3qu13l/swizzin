#!/bin/bash
# Uptime Kuma remover

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/uptimekuma
. /etc/swizzin/sources/functions/uptimekuma

remove_unit uptimekuma
if [[ -f $uptimekuma_ping_conf ]]; then
    rm -f "$uptimekuma_ping_conf"
    # the kernel's default, until the next boot reads what the system has
    sysctl -q -w net.ipv4.ping_group_range="1 0" >> "$log" 2>&1
fi
rm_if_exists "$uptimekuma_dir"
rm_if_exists "${uptimekuma_dir}.new"
rm_if_exists "${uptimekuma_dir}.old"
# its monitors, history and settings stay unless the master asks; UPTIMEKUMA_PURGE=yes answers without a question
datadir=$(_uptimekuma_datadir)
if ask_purge uptimekuma "Delete Uptime Kuma's monitors, history and settings in ${datadir}?"; then
    rm_as_user "$(_get_master_username)" "$datadir"
else
    echo_info "Uptime Kuma's data stays in ${datadir}: a new install uses it again"
fi
if [[ -f $uptimekuma_nginx_conf ]]; then
    rm -f "$uptimekuma_nginx_conf"
    nginx_reload
fi
swizdb clear uptimekuma/nginx-port
rm_if_exists /install/.uptimekuma.lock
