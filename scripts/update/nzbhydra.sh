#!/bin/bash
# Installs before December 2026 left NZBHydra without a login (authType NONE): any local account, or the network
# without nginx, used it and read its indexer API keys. It gets the master's
[[ -f /install/.nzbhydra.lock ]] || exit 0
#shellcheck source=sources/functions/nzbhydra
. /etc/swizzin/sources/functions/nzbhydra
master=$(_get_master_username)
conf=$(nzbhydra_config "$master")
# only the state the install left, no login and no account: a login the admin set up is left alone
(cd / && runuser -u "$master" -- grep -qsE '^ +authType: "?NONE"?$' "$conf") || exit 0
if ! (cd / && runuser -u "$master" -- grep -qsE '^ +users: \[ *\]$' "$conf"); then
    echo_warn "NZBHydra has accounts but its login is off: turn it on in its Config > Authorization"
    exit 0
fi
echo_progress_start "Turning on the NZBHydra login (the master's)"
if ! nzbhydra_set_login "$master" "$(_get_user_password "$master")"; then
    echo_warn "NZBHydra still has no login of its own (see $log): set one in its Config > Authorization"
fi
echo_progress_done
exit 0
