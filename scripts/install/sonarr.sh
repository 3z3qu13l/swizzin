#!/bin/bash
# Sonarr Installer
# GPLv3 applies
# The steps it shares with the other *arr apps are in sources/functions/servarr

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/servarr
. /etc/swizzin/sources/functions/servarr

servarr_install sonarr || exit 1
