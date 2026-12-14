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

release_up_to_date Requestrr thomst08/requestrr "$(cat "$requestrr_dir/VERSION" 2> /dev/null)" "$requestrr_dir" && exit 0
requestrr_download_latest
echo_success "Requestrr upgraded"
