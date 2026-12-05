#!/bin/bash
# Uptime Kuma upgrader: the latest stable release, its database migrates on the next start

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/uptimekuma
. /etc/swizzin/sources/functions/uptimekuma

if [[ ! -f /install/.uptimekuma.lock ]]; then
    echo_error "Uptime Kuma doesn't appear to be installed!"
    exit 1
fi

uptimekuma_download_latest
echo_success "Uptime Kuma upgraded"
