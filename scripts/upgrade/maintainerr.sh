#!/bin/bash
# Maintainerr upgrader: the latest release, built again only when it is newer; its database migrates on the next start

#shellcheck source=sources/functions/maintainerr
. /etc/swizzin/sources/functions/maintainerr

upgrade_release maintainerr Maintainerr maintainerr/Maintainerr "$maintainerr_dir"
