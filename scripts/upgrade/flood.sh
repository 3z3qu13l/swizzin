#!/bin/bash
# Flood Upgrade Script
# Author: liara

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/flood
. /etc/swizzin/sources/functions/flood

upgrade_release flood Flood jesec/flood "$flood_dir"
if [[ ! -f /install/.nginx.lock ]]; then
    # opens Flood once every user has made their account
    # shellcheck disable=SC2119 # its arguments are optional, none needed here
    flood_listen_no_nginx
fi
# upgraded, but not for them: named above
((${#_flood_down[@]} == 0)) || exit 1
