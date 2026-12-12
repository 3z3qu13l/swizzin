#! /bin/bash

if [[ -f /install/.panel.lock ]]; then
    chown -R swizzin: /opt/swizzin
    chown -R swizzin: /opt/.venv/swizzin
    # Handles its own prints FYI
    bash /usr/local/bin/swizzin/upgrade/panel.sh
fi
