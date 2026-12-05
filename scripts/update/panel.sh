#! /bin/bash

if [[ -f /install/.panel.lock ]]; then
    #shellcheck source=sources/functions/panel
    . /etc/swizzin/sources/functions/panel
    chown -R swizzin: /opt/swizzin
    chown -R swizzin: /opt/.venv/swizzin
    # Handles its own prints FYI
    bash /usr/local/bin/swizzin/upgrade/panel.sh

    # also rewrites the rules that sudo-rs rejects (Ubuntu 26.04)
    if ! grep -qs SYSDCMNDS /etc/sudoers.d/panel || ! visudo -cqf /etc/sudoers.d/panel > /dev/null 2>&1; then
        echo_progress_start "Updating panel sudoers"
        panel_sudoers && echo_progress_done
    fi
fi
