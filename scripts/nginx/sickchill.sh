#!/bin/bash
# Nginx configuration for sickchill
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
user=$(_get_master_username)
conf=/opt/sickchill/config.ini
edit=(sed -e "s/web_root.*/web_root = \/sickchill/g" -e "s/web_host.*/web_host = 127.0.0.1/g")
# it writes its config when it stops: stopped only when there is something to change. As its owner: the folder is theirs
nginx_rewrite_stopped sickchill "$user" "$conf" "Could not set SickChill's address and base URL" "${edit[@]}"

# The login nginx asks goes on to SickChill, whose own basic login (the master's) checks it: one prompt
nginx_app_conf /etc/nginx/apps/sickchill.conf "SickChill" << SRC || exit 1
$(nginx_bare_redirect sickchill)

location /sickchill {
    include /etc/nginx/snippets/proxy.conf;
    proxy_pass        http://127.0.0.1:8081/sickchill;
    auth_basic "What's the password?";
    auth_basic_user_file /etc/htpasswd.d/htpasswd.${user};
}
SRC
