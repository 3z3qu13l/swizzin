#!/bin/bash
# Seerr upgrader: the latest release, built again only when it is newer; its database migrates on the next start

#shellcheck source=sources/functions/seerr
. /etc/swizzin/sources/functions/seerr

upgrade_release seerr Seerr seerr-team/seerr "$seerr_dir"
