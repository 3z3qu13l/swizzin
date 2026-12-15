#!/bin/bash
# Kavita remover

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

remove_unit kavita
# the download folder of an upgrade whose old release could not be put back
rm_if_exists /opt/kavita /opt/kavita.swizzin.*
if [[ -f /install/.nginx.lock ]]; then
    rm_if_exists /etc/nginx/apps/kavita.conf
    systemctl reload nginx
fi
rm_if_exists /install/.kavita.lock
