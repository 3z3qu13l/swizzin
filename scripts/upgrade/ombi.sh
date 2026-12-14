#!/bin/bash
if [[ ! -f /install/.ombi.lock ]]; then
    echo_error "Ombi not installed"
    exit 1
fi

#shellcheck source=sources/functions/ombi
. /etc/swizzin/sources/functions/ombi

release_up_to_date Ombi Ombi-app/Ombi "$(cat /opt/Ombi/.swizzin-version 2> /dev/null)" /opt/Ombi && exit 0
ombi_github_upgrade
echo_success "Ombi upgraded"
