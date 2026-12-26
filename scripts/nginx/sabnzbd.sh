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

nginx_app_conf /etc/nginx/apps/sabnzbd.conf "SABnzbd" << SAB || exit 1
$(nginx_bare_redirect sabnzbd)

location /sabnzbd {
  include /etc/nginx/snippets/proxy.conf;
  proxy_pass        http://127.0.0.1:65080/sabnzbd;
  auth_basic "What's the password?";
  auth_basic_user_file /etc/htpasswd.d/htpasswd.${user};
  proxy_set_header Authorization "";
}
SAB
