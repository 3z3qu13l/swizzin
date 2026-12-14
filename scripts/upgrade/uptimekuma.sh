#!/bin/bash
# Uptime Kuma upgrader: the latest stable release, its database migrates on the next start

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/uptimekuma
. /etc/swizzin/sources/functions/uptimekuma

if [[ ! -f /install/.uptimekuma.lock ]]; then
    echo_error "Uptime Kuma doesn't appear to be installed!"
    exit 1
fi

# the build takes minutes: not for the version already there
release_up_to_date "Uptime Kuma" louislam/uptime-kuma "$(node_package_field "$uptimekuma_dir/package.json" version)" "$uptimekuma_dir" && exit 0
uptimekuma_download_latest
echo_success "Uptime Kuma upgraded"
