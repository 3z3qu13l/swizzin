#!/bin/bash
# Notifiarr upgrader

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/notifiarr
. /etc/swizzin/sources/functions/notifiarr

if [[ ! -f /install/.notifiarr.lock ]]; then
    echo_error "Notifiarr doesn't appear to be installed!"
    exit 1
fi

release_up_to_date Notifiarr Notifiarr/notifiarr "$(cat "${notifiarr_bin%/*}/VERSION" 2> /dev/null)" "${notifiarr_bin%/*}" && exit 0
notifiarr_download_latest
echo_success "Notifiarr upgraded"
