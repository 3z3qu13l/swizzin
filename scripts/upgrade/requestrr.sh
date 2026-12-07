#!/bin/bash
# Requestrr upgrader: the latest release, its settings.json upgrades on the next start

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/requestrr
. /etc/swizzin/sources/functions/requestrr

if [[ ! -f /install/.requestrr.lock ]]; then
    echo_error "Requestrr doesn't appear to be installed!"
    exit 1
fi

requestrr_download_latest
echo_success "Requestrr upgraded"
