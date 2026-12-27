#!/bin/bash
# Maintainerr upgrader: the latest release, built again only when it is newer; its database migrates on the next start

#shellcheck source=sources/functions/maintainerr
. /etc/swizzin/sources/functions/maintainerr

# also when the release is the latest: a folder an earlier install opened to a whole group
maintainerr_socket_dir || exit 1
upgrade_release maintainerr Maintainerr maintainerr/Maintainerr "$maintainerr_dir"
