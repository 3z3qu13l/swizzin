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
release_up_to_date Maintainerr maintainerr/Maintainerr "$(maintainerr_installed_version)" "$maintainerr_dir" && exit 0

maintainerr_download_latest
echo_success "Maintainerr upgraded to $(maintainerr_installed_version)"
