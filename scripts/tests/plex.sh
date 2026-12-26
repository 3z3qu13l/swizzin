#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests
#shellcheck source=sources/functions/plex
. /etc/swizzin/sources/functions/plex

check_service "plexmediaserver" || BAD=true
check_port "32400" || BAD=true
if plex_unclaimed; then
    plex_warn_unclaimed
    check_local_guard "Plex, not claimed," 32400
    BAD=true
elif _local_guarded 32400; then
    echo_warn "Plex is claimed, but still closed to your devices: run box update"
    BAD=true
fi

evaluate_bad "plex"
