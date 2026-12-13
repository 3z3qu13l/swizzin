#!/bin/bash
# *Arr Installer for Prowlarr
# Refactored from existing files by FlyingSausages and others
# Bakerboy448 2021 for Swizzin
# The steps it shares with the other *arr apps are in sources/functions/servarr

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/servarr
. /etc/swizzin/sources/functions/servarr

servarr_install prowlarr || exit 1
