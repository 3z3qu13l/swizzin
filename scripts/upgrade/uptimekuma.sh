#!/bin/bash
# Uptime Kuma upgrader: the latest stable release, its database migrates on the next start

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/uptimekuma
. /etc/swizzin/sources/functions/uptimekuma

upgrade_release uptimekuma "Uptime Kuma" louislam/uptime-kuma "$uptimekuma_dir"
