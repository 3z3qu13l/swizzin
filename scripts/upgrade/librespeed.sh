#!/bin/bash
# LibreSpeed upgrader: the latest release, also in place of the git clone of master older installs made

if [[ ! -f /install/.librespeed.lock ]]; then
    echo_error "LibreSpeed doesn't appear to be installed!"
    exit 1
fi

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/librespeed
. /etc/swizzin/sources/functions/librespeed

version=$(github_latest_version librespeed/speedtest) || {
    echo_error "Could not find the latest LibreSpeed release"
    exit 1
}
if [[ $(librespeed_installed_version) == "${version#v}" ]]; then
    echo_info "LibreSpeed is already the latest release (${version})"
    exit 0
fi
librespeed_install_release "$version"
echo_success "LibreSpeed upgraded to ${version}"
