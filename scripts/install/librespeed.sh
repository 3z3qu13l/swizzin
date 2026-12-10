#!/bin/bash
# Librespeed installer for swizzin
# Author: hwcltjn

if [[ ! -f /install/.nginx.lock ]]; then
    echo_error "Web server not detected. Please install nginx and restart panel install."
    exit 1
fi

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/librespeed
. /etc/swizzin/sources/functions/librespeed

function _installLibreSpeed1() {
    local version
    version=$(github_latest_version librespeed/speedtest) || {
        echo_error "Could not find the latest LibreSpeed release"
        exit 1
    }
    librespeed_install_release "$version"
}

function _installLibreSpeed2() {
    touch /install/.librespeed.lock
}

function _installLibreSpeed3() {
    if [[ -f /install/.nginx.lock ]]; then
        echo_progress_start "Configuring nginx"
        bash /usr/local/bin/swizzin/nginx/librespeed.sh
        systemctl reload nginx
        echo_progress_done "nginx configured"
    fi
}

function _installLibreSpeed4() {
    echo_success "LibreSpeed installed"
    sleep 5
    systemctl reload nginx
}

function _installLibreSpeed5() {
    exit
}

# the conf first: without it, the default site would serve /srv/librespeed as plain files
_installLibreSpeed3
_installLibreSpeed1
_installLibreSpeed2
_installLibreSpeed4
_installLibreSpeed5
