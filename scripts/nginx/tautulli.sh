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
if [[ ! -f /etc/nginx/apps/tautulli.conf ]]; then
    cat > /etc/nginx/apps/tautulli.conf << RAD
location /plexpy {
  return 301 /tautulli/;
}


location /tautulli {
  include /etc/nginx/snippets/proxy.conf;
  proxy_pass        http://127.0.0.1:8181/tautulli;
}
RAD
fi
conf=/opt/tautulli/config.ini
# Tautulli writes it back unquoted, maybe with slashes: those forms are right as they are
edit=(sed -e '/http_root = "\?\/\?tautulli\/\?"\?$/!s/http_root.*/http_root = "tautulli"/g' -e "s/http_host.*/http_host = 127.0.0.1/g")
# it writes its config when it stops: stopped only when there is something to change. As its owner: the folder is theirs
if nginx_filter_changes tautulli "$conf" "${edit[@]}"; then
    isactive=$(systemctl is-active tautulli)
    [[ $isactive == "active" ]] && systemctl stop tautulli
    _rewrite_file tautulli "$conf" "${edit[@]}" || echo_warn "Could not set Tautulli's address and base URL (see $log)"
    if [[ $isactive == "active" ]]; then
        systemctl start tautulli
    fi
fi
