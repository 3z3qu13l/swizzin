#!/bin/bash
# Decluttarr upgrader: the latest tag in a new venv, config.yaml kept
# no-rollback: decluttarr_download_latest links the previous build again when the new one does not keep running

#shellcheck source=sources/functions/decluttarr
. /etc/swizzin/sources/functions/decluttarr

decluttarr_download_latest
echo_success "Decluttarr upgraded"
