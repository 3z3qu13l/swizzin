#!/bin/bash
# Requestrr upgrader: the latest release, its settings.json upgrades on the next start

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/requestrr
. /etc/swizzin/sources/functions/requestrr

upgrade_release requestrr Requestrr thomst08/requestrr "$requestrr_dir"
