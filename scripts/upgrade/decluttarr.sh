#!/bin/bash
# Decluttarr upgrader: the latest tag in a new venv, config.yaml kept

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/decluttarr
. /etc/swizzin/sources/functions/decluttarr

if [[ ! -f /install/.decluttarr.lock ]]; then
    echo_error "Decluttarr doesn't appear to be installed!"
    exit 1
fi

decluttarr_download_latest
echo_success "Decluttarr upgraded"
