#!/bin/bash
# Gotify upgrader

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/gotify
. /etc/swizzin/sources/functions/gotify

if [[ ! -f /install/.gotify.lock ]]; then
    echo_error "Gotify doesn't appear to be installed!"
    exit 1
fi

gotify_download_latest
echo_success "Gotify upgraded"
