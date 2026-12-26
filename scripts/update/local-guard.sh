#!/bin/bash
# The owner-only rules of the users' web interfaces, Seerr's and jfa-go's ports (local_guard_update): written for the
# installs made before them, then kept in step with a port changed in an app's own settings. On a server with none of
# these apps it does nothing. A server whose kernel has no nftables (some containers) gets the warning, not a failed update

#shellcheck source=sources/functions/localguard
. /etc/swizzin/sources/functions/localguard
#shellcheck source=sources/functions/komga
. /etc/swizzin/sources/functions/komga
#shellcheck source=sources/functions/kavita
. /etc/swizzin/sources/functions/kavita
# a Komga or a Kavita that never got an account: another local account would become its admin
[[ -f /install/.komga.lock && ! -f $(_komga_config)/.swizzin-open ]] && firststart_guard komga "$(_komga_port)"
[[ -f /install/.kavita.lock && ! -f $kavita_dir/config/.swizzin-open ]] && firststart_guard kavita "$(kavita_port)"
# shellcheck disable=SC2119 # its arguments are optional, none needed here
local_guard_update || exit 0
if [[ -f /install/.plex.lock ]]; then
    #shellcheck source=sources/functions/plex
    . /etc/swizzin/sources/functions/plex
    if plex_unclaimed; then plex_warn_unclaimed; fi
fi
