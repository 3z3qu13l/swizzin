#!/bin/bash

# The old link had no .sh, so /etc/profile never loaded it
if [[ $(readlink /etc/profile.d/debug) == /etc/swizzin/* ]]; then rm -f /etc/profile.d/debug; fi
# A snippet, not a link: every login shell reads profile.d, and the functions file is readable by root only
if [[ ! -e /etc/profile.d/swizzin-debug.sh ]]; then
    cat > /etc/profile.d/swizzin-debug.sh << 'SNIPPET'
if [ "$(id -u)" -eq 0 ] && [ -r /etc/swizzin/sources/functions/debug ]; then
    . /etc/swizzin/sources/functions/debug
fi
SNIPPET
    echo_info "As root, debug <service> shows the journal of a service (from the next login)"
fi
