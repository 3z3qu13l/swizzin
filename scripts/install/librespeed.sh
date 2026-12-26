#!/bin/bash
# Librespeed installer for swizzin
# Author: hwcltjn

if [[ ! -f /install/.nginx.lock ]]; then
    echo_error "Web server not detected. Install nginx, then install LibreSpeed again."
    exit 1
fi

#shellcheck source=sources/functions/librespeed
. /etc/swizzin/sources/functions/librespeed

# the conf first: without it, the default site would serve /srv/librespeed as plain files
nginx_app_setup librespeed LibreSpeed
librespeed_download_latest
touch /install/.librespeed.lock
echo_success "LibreSpeed installed"
