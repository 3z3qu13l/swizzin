#! /bin/bash

if [[ -f /install/.panel.lock ]]; then
    chown -R swizzin: /opt/swizzin
    chown -R swizzin: /opt/.venv/swizzin
    # Handles its own prints FYI
    bash /usr/local/bin/swizzin/upgrade/panel.sh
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
