#!/bin/bash
# Nginx Configuration for Emby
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
if [[ ! -f /etc/nginx/apps/emby.conf ]]; then
    nginx_login_zone
    cat > /etc/nginx/apps/emby.conf << EMB
location /emby/ {
  rewrite /emby/(.*) /\$1 break;
  include /etc/nginx/snippets/proxy.conf;
  proxy_set_header Upgrade \$http_upgrade;
  proxy_set_header Connection \$http_connection;
  proxy_pass        http://127.0.0.1:8096/;

  # Emby's own login and password reset, which nothing else slows down. Its web client puts /emby once more before the API path
  location ~* ^/emby/(emby/)?users/(authenticatebyname|[^/]+/authenticate|forgotpassword(/pin)?)\$ {
    limit_req zone=swizzin_login burst=10 nodelay;
    limit_req_status 429;
    rewrite /emby/(.*) /\$1 break;
    proxy_pass http://127.0.0.1:8096;
  }
}
EMB
fi
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/emby
. /etc/swizzin/sources/functions/emby
# Emby listens on every address and has no setting to change it: port 8096, plain HTTP, would bypass nginx's HTTPS
emby_remote_filter off ||
    echo_warn "Emby still answers every address on port 8096, over plain HTTP: it is stopped, its first-run wizard is not done, or it refused the master's swizzin password (box chpasswd does not change Emby's). Fix that, then run bash /etc/swizzin/scripts/nginx/emby.sh"
