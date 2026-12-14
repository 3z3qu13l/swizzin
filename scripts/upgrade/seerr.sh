#!/bin/bash
# Seerr upgrader: the latest release, built again only when it is newer; its database migrates on the next start

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/seerr
. /etc/swizzin/sources/functions/seerr

if [[ ! -f /install/.seerr.lock ]]; then
    echo_error "Seerr doesn't appear to be installed!"
    exit 1
fi

# the build takes minutes and gigabytes of memory: not for the version already there
release_up_to_date Seerr seerr-team/seerr "$(seerr_installed_version)" "$seerr_dir" && exit 0

seerr_download_latest
echo_success "Seerr upgraded to $(seerr_installed_version)"
