#!/bin/bash
# Sportarr upgrader: the latest stable release, its database migrates on the next start

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/sportarr
. /etc/swizzin/sources/functions/sportarr

if [[ ! -f /install/.sportarr.lock ]]; then
    echo_error "Sportarr doesn't appear to be installed!"
    exit 1
fi

sportarr_download_latest
echo_success "Sportarr upgraded"
