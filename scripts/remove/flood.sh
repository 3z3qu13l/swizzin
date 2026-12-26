#!/bin/bash
# Flood uninstaller
# Author: liara

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

remove_instances flood "Flood accounts and settings" "a new install uses them again" .config/flood
remove_release /opt/flood
nginx_app_remove flood /etc/nginx/apps/flood.conf /etc/nginx/conf.d/swizzin-*.flood.conf
rm -f /install/.flood.lock
