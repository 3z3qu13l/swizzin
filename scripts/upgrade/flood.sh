#!/bin/bash
# Flood Upgrade Script
# Author: liara

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/flood
. /etc/swizzin/sources/functions/flood

if [[ ! -f /install/.flood.lock ]]; then
    echo_error "Flood doesn't appear to be installed!"
    exit 1
fi
release_up_to_date Flood jesec/flood "$(flood_installed_version)" "$flood_dir" || flood_download_latest
if [[ ! -f /install/.nginx.lock ]]; then
    # opens Flood once every user has made their account
    # shellcheck disable=SC2119 # its arguments are optional, none needed here
    flood_listen_no_nginx
fi
echo_success "Flood upgraded"
