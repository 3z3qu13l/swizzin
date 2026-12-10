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
user=$(cut -d: -f1 < /root/.master.info)
if [[ ! -f /etc/nginx/apps/sickchill.conf ]]; then
    cat > /etc/nginx/apps/sickchill.conf << SRC
location /sickchill {
    include /etc/nginx/snippets/proxy.conf;
    proxy_pass        http://127.0.0.1:8081/sickchill;
    auth_basic "What's the password?";
    auth_basic_user_file /etc/htpasswd.d/htpasswd.${user};
}
SRC
fi
conf=/opt/sickchill/config.ini
edit=(sed -e "s/web_root.*/web_root = \/sickchill/g" -e "s/web_host.*/web_host = 127.0.0.1/g")
# it writes its config when it stops: stopped only when there is something to change. As its owner: the folder is theirs
if nginx_filter_changes "$user" "$conf" "${edit[@]}"; then
    isactive=$(systemctl is-active sickchill)
    [[ $isactive == "active" ]] && systemctl stop sickchill
    _rewrite_file "$user" "$conf" "${edit[@]}" || echo_warn "Could not set SickChill's address and base URL (see $log)"
    if [[ $isactive == "active" ]]; then
        systemctl start sickchill
    fi
fi
