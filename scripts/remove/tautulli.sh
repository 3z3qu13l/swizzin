#!/bin/bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

remove_unit tautulli
rm -rf /opt/tautulli
rm -rf /opt/.venv/tautulli
uid=$(id -u tautulli 2> /dev/null) && ((uid < 1000)) && userdel tautulli >> "$log" 2>&1
rm /install/.tautulli.lock
rm -f /etc/nginx/apps/tautulli.conf
nginx_reload
