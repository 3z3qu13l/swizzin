#!/bin/bash
# Maintainerr upgrader: the latest release, built again only when it is newer; its database migrates on the next start

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/maintainerr
. /etc/swizzin/sources/functions/maintainerr

if [[ ! -f /install/.maintainerr.lock ]]; then
    echo_error "Maintainerr doesn't appear to be installed!"
    exit 1
fi

# the build takes minutes and gigabytes of memory: not for the version already there
latest=$(github_latest_version maintainerr/Maintainerr)
if [[ -n $latest && ${latest#v} == "$(maintainerr_installed_version)" ]]; then
    echo_info "Maintainerr is already at ${latest#v}, its latest release"
    exit 0
fi

maintainerr_download_latest
echo_success "Maintainerr upgraded to $(maintainerr_installed_version)"
