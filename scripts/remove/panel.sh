#!/bin/bash
# Removes the original swizzin panel, no longer installed, from a server that still runs it

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

remove_unit panel
rm -rf /opt/swizzin
rm -rf /opt/.venv/swizzin
if [ -z "$(ls -A /opt/.venv 2> /dev/null)" ]; then
    rm -rf /opt/.venv
fi
rm -f /etc/nginx/apps/panel.conf
nginx_reload
rm -f /etc/sudoers.d/panel
setfacl -x u:swizzin /etc/htpasswd > /dev/null 2>&1
# The panel's system account and group, with their ACL on each home. A swizzin account that is not a system one
# (a box user of that name) is left alone. setfacl runs as the user: a symlink in their home never makes root change another file
if uid=$(id -u swizzin 2> /dev/null) && ((uid < 1000)); then
    for u in $(_get_user_list); do
        (cd / && runuser -u "$u" -- setfacl -P -x g:swizzin "/home/$u") >> "$log" 2>&1
    done
    userdel swizzin >> "$log" 2>&1
    if getent group swizzin > /dev/null; then groupdel swizzin >> "$log" 2>&1; fi
fi
rm -f /install/.panel.lock
