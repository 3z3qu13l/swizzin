#!/bin/bash
# Superstation IPTV upgrader: the latest release, its data backed up before the swap

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/superstation
. /etc/swizzin/sources/functions/superstation

upgrade_release superstation Superstation austin-72/superstation-iptv "$superstation_dir"
