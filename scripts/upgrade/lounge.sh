#!/usr/bin/env bash
# The Lounge upgrader: the new release stays only once it answers, otherwise the old one comes back with config.js and
# the users' files

if [[ ! -f /install/.lounge.lock ]]; then
    echo_error "lounge does not appear to be installed!"
    exit 1
fi

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/lounge
. /etc/swizzin/sources/functions/lounge

lounge_from_yarn_global
release_up_to_date "The Lounge" thelounge/thelounge "$(lounge_installed_version)" "$lounge_dir" && exit 0
lounge_download_latest
echo_success "The Lounge upgraded"
