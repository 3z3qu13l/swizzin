#!/bin/bash
# The owner-only rules of the users' web interfaces, Seerr's and jfa-go's ports (local_guard_update): written for the
# installs made before them, then kept in step with a port changed in an app's own settings. On a server with none of
# these apps it does nothing. A server whose kernel has no nftables (some containers) gets the warning, not a failed update

#shellcheck source=sources/functions/localguard
. /etc/swizzin/sources/functions/localguard
# shellcheck disable=SC2119 # its arguments are optional, none needed here
local_guard_update || exit 0
