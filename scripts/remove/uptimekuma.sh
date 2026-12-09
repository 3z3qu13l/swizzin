#!/bin/bash
# Uptime Kuma remover

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/uptimekuma
. /etc/swizzin/sources/functions/uptimekuma

remove_unit uptimekuma
rm_if_exists "$uptimekuma_dir"
rm_if_exists "${uptimekuma_dir}.new"
rm_if_exists "${uptimekuma_dir}.old"
rm_if_exists "$(_uptimekuma_datadir)"
if [[ -f $uptimekuma_nginx_conf ]]; then
    rm -f "$uptimekuma_nginx_conf"
    nginx_reload
fi
swizdb clear uptimekuma/nginx-port
rm_if_exists /install/.uptimekuma.lock
