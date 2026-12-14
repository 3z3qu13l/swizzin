#!/bin/bash
# navidrome upgrader
# byte 2021 for Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/navidrome
. /etc/swizzin/sources/functions/navidrome

if [[ ! -f /install/.navidrome.lock ]]; then
    echo_error "navidrome doesn't appear to be installed!"
    exit 1
fi

release_up_to_date Navidrome navidrome/navidrome "$(navidrome_installed_version)" "$navidrome_opt" && exit 0
_navidrome_download_latest
echo_success "navidrome upgraded"
