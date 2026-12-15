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

release_up_to_date Gotify gotify/server "$(gotify_installed_version)" "$gotify_opt" && exit 0
gotify_download_latest
echo_success "Gotify upgraded"
