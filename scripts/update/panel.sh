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
elif grep -qsx "Description=swizzin panel service" /etc/systemd/system/panel.service; then
    # left by box remove panel before it removed them
    echo_progress_start "Removing the unit and the account the removed panel left"
    #shellcheck source=sources/functions/utils
    . /etc/swizzin/sources/functions/utils
    #shellcheck source=sources/functions/panel
    . /etc/swizzin/sources/functions/panel
    remove_unit panel
    panel_account_remove
    echo_progress_done
fi
