#!/bin/bash
# Nginx Configuration for Syncthing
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
MASTER=$(_get_master_username)
# The login nginx asks goes on to Syncthing, whose own login (the master's) takes it: one prompt
nginx_app_conf /etc/nginx/apps/syncthing.conf "Syncthing" << SYNC || exit 1
location /syncthing/ {
  proxy_pass              http://127.0.0.1:8384/;
  proxy_set_header        Host \$proxy_host;
  proxy_set_header        X-Real-IP \$remote_addr;
  proxy_set_header        X-Forwarded-For \$remote_addr;
  proxy_set_header        X-Forwarded-Proto \$scheme;
  auth_basic "What's the password?";
  auth_basic_user_file /etc/htpasswd.d/htpasswd.${MASTER};
}
SYNC

# back on 127.0.0.1 after box remove nginx opened it
#shellcheck source=sources/functions/syncthing
. /etc/swizzin/sources/functions/syncthing
syncthing_gui_address "$MASTER" 0.0.0.0 127.0.0.1
if [[ $? == 1 ]]; then
    echo_warn "Syncthing's web page still listens on every address (see $log): set its GUI listen address to 127.0.0.1:8384"
fi
