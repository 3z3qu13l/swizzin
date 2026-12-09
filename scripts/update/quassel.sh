#!/bin/bash
# The Quassel core used to be installed unconfigured: the first client to connect set it up and created its admin. A
# core still unconfigured gets an SQLite storage with the master as its first user; a configured one is left alone
[[ -f /install/.quassel.lock ]] || exit 0
#shellcheck source=sources/functions/quassel
. /etc/swizzin/sources/functions/quassel
quassel_configured && exit 0

master=$(_get_master_username)
active=$(systemctl is-active quasselcore)
systemctl stop quasselcore
if quassel_setup "$master" "$(_get_user_password "$master")"; then
    echo_info "The Quassel core is set up: connect to it as ${master}, with the master password"
elif quassel_configured; then
    echo_warn "The Quassel core has a storage but no account for ${master} (see $log): add one with quasselcore --add-user as quasselcore"
else
    echo_warn "Could not set up the Quassel core (see $log): the first client to connect still creates its admin"
fi
[[ $active == active ]] && systemctl start quasselcore
exit 0
