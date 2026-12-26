#!/bin/bash
# Nginx configuration for sabnzbd
# Author: liara
# Copyright (C) 2017 Swizzin
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/sabnzbd
. /etc/swizzin/sources/functions/sabnzbd
user=$(_get_master_username)

# it writes its config when it stops: stopped only when there is something to change
nginx_rewrite_stopped sabnzbd "$user" "/home/${user}/.config/sabnzbd/sabnzbd.ini" "Could not set SABnzbd's address and base URL" "${sabnzbd_behind_nginx[@]}"

nginx_app_location sabnzbd http://127.0.0.1:65080/sabnzbd/ | nginx_app_conf /etc/nginx/apps/sabnzbd.conf SABnzbd || exit 1
