#!/bin/bash
# Dispatcharr upgrader: the latest stable release, its database migrated after a dump

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/dispatcharr
. /etc/swizzin/sources/functions/dispatcharr

if [[ ! -f /install/.dispatcharr.lock ]]; then
    echo_error "Dispatcharr doesn't appear to be installed!"
    exit 1
fi

dispatcharr_write_uwsgi_ini
dispatcharr_download_latest
echo_success "Dispatcharr upgraded"
