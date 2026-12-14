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

release_up_to_date Sportarr Sportarr/Sportarr "$(cat "$sportarr_dir/VERSION" 2> /dev/null)" "$sportarr_dir" && exit 0
sportarr_download_latest
echo_success "Sportarr upgraded"
