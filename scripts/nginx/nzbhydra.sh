#!/bin/bash
# Nginx configuration for nzbhydra
# Author: liara
# Copyright (C) 2017 Swizzin
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
user=$(_get_master_username)

conf=/home/${user}/.config/nzbhydra2/nzbhydra.yml
edit=(sed -e "s/urlBase.*/urlBase: \"\/nzbhydra\"/g" -e "s/host: \"0.0.0.0\"/host: \"127.0.0.1\"/g")
# stopped only when there is something to change
nginx_rewrite_stopped nzbhydra "$user" "$conf" "Could not set NZBHydra's address and base URL" "${edit[@]}"

# The login nginx asks goes on to NZBHydra, whose own basic login (the master's) checks it: one prompt
nginx_app_conf /etc/nginx/apps/nzbhydra.conf "NZBHydra" << RAD || exit 1
$(nginx_bare_redirect nzbhydra)

location /nzbhydra {
  include /etc/nginx/snippets/proxy.conf;
  proxy_pass        http://127.0.0.1:5076/nzbhydra;
  auth_basic "What's the password?";
  auth_basic_user_file /etc/htpasswd.d/htpasswd.${user};
}
RAD
