#!/bin/bash
# Komga upgrader

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/komga
. /etc/swizzin/sources/functions/komga

if [[ ! -f /install/.komga.lock ]]; then
    echo_error "Komga doesn't appear to be installed!"
    exit 1
fi

komga_dependencies
up_to_date=
release_up_to_date Komga gotson/komga "$(cat "$komga_dir/.swizzin-version" 2> /dev/null)" "$komga_dir" && up_to_date=1
[[ -n $up_to_date ]] || komga_download_latest
# an install that could not claim Komga left it closed: retried here, also when up to date
komga_claim
[[ -n $up_to_date ]] || echo_success "Komga upgraded"
