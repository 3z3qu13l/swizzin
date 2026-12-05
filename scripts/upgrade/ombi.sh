#!/bin/bash
if [[ ! -f /install/.ombi.lock ]]; then
    echo_error "Ombi not installed"
    exit 1
fi

#shellcheck source=sources/functions/ombi
. /etc/swizzin/sources/functions/ombi

if ombi_from_github; then
    if ombi_from_apt; then
        ombi_migrate_to_github || exit 1
    else
        ombi_github_upgrade || exit 1
    fi
    echo_success "Ombi upgraded"
    exit 0
fi

apt_update
ombi_index_link
apt_install --only-upgrade ombi
echo_success "Ombi upgraded"
