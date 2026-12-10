#!/bin/bash

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/panel
. /etc/swizzin/sources/functions/panel

remove_unit panel
rm -rf /srv/panel > /dev/null 2>&1
rm -rf /opt/swizzin
rm -rf /opt/.venv/swizzin
if [ -z "$(ls -A /opt/.venv 2> /dev/null)" ]; then
    rm -rf /opt/.venv
fi
rm -f /etc/nginx/apps/panel.conf
nginx_reload
rm -f /etc/sudoers.d/panel
setfacl -x u:swizzin /etc/htpasswd > /dev/null 2>&1
panel_account_remove
rm /etc/cron.d/set_interface > /dev/null 2>&1
rm -f /install/.panel.lock
