#!/bin/bash

# Also after box remove deluge, which left it there
if [[ -f /etc/skel/.config/deluge/plugins/ltConfig-2.0.0.egg ]]; then
    #shellcheck source=sources/functions/deluge
    . /etc/swizzin/sources/functions/deluge
    deluge_skel_cleanup
    echo_info "Removed Deluge's ltConfig plugin from /etc/skel: accounts created from now on no longer get a ~/.config/deluge"
fi
