#!/bin/bash
# Uptime Kuma remover

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/uptimekuma
. /etc/swizzin/sources/functions/uptimekuma

remove_app uptimekuma "Uptime Kuma" "monitors, history and settings" "$(_uptimekuma_datadir)" "$(_get_master_username)" "$uptimekuma_dir"
if [[ -f $uptimekuma_ping_conf ]]; then
    rm -f "$uptimekuma_ping_conf"
    # the kernel's default, until the next boot reads what the system has
    sysctl -q -w net.ipv4.ping_group_range="1 0" >> "$log" 2>&1
fi
