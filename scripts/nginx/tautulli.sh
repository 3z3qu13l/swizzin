#!/bin/bash
# Nginx Configuration for Tautulli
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
conf=/opt/tautulli/config.ini
# Tautulli writes it back unquoted, maybe with slashes: those forms are right as they are. http_proxy: it reads the
# visitor's address in X-Forwarded-For. Else all of them are 127.0.0.1, and ten wrong passwords lock everyone out
edit=(sed -e '/http_root = "\?\/\?tautulli\/\?"\?$/!s/http_root.*/http_root = "tautulli"/g' -e "s/http_host.*/http_host = 127.0.0.1/g"
    -e 's/^http_proxy = .*/http_proxy = 1/')
# it writes its config when it stops: stopped only when there is something to change. As its owner: the folder is theirs
nginx_rewrite_stopped tautulli tautulli "$conf" "Could not set Tautulli's address and base URL" "${edit[@]}"

nginx_login_zone
nginx_app_conf /etc/nginx/apps/tautulli.conf "Tautulli" << RAD || exit 1
location /tautulli {
  include /etc/nginx/snippets/proxy.conf;
  # Tautulli builds its addresses with it: never the one a visitor sends
  proxy_set_header  X-Forwarded-Host \$http_host;
  proxy_pass        http://127.0.0.1:8181/tautulli;
  $(nginx_error_quiet)

  # its login, which itself counts each IPv6 address apart
  location ~* ^/tautulli/(.*/)?auth/signin {
    $(nginx_login_limit login)
    proxy_pass http://127.0.0.1:8181;
  }
}
RAD
