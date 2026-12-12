#!/bin/bash
# The panel is no longer installed: swizdash replaces it, every user logs in to it. Removed only on the admin's word.
if [[ -f /install/.panel.lock ]]; then
    echo_warn "The swizzin panel is no longer maintained: swizdash replaces it, every user logs in to it (box install swizdash). Then: box remove panel"
fi
