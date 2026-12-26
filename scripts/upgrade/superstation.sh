#!/bin/bash
# Superstation IPTV upgrader: the latest release, its data backed up before the swap

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/superstation
. /etc/swizzin/sources/functions/superstation

if [[ ! -f /install/.superstation.lock ]]; then
    echo_error "Superstation doesn't appear to be installed!"
    exit 1
fi

release_up_to_date Superstation austin-72/superstation-iptv "$(cat "$superstation_dir/.swizzin-version" 2> /dev/null)" "$superstation_dir" && exit 0
superstation_download_latest
echo_success "Superstation upgraded"
