#!/bin/bash
# navidrome upgrader
# byte 2021 for Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/navidrome
. /etc/swizzin/sources/functions/navidrome

upgrade_release navidrome Navidrome navidrome/navidrome "$navidrome_opt"
