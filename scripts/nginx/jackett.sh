#!/bin/bash
# Nginx configuration for Jackett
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
nginx_app_conf /etc/nginx/apps/jackett.conf "Jackett" << RAD || exit 1
$(nginx_bare_redirect jackett)

location /jackett/ {
  include /etc/nginx/snippets/proxy.conf;
  proxy_pass http://127.0.0.1:9117/jackett/;
  auth_basic "What's the password?";
  auth_basic_user_file /etc/htpasswd.d/htpasswd.${MASTER};
  proxy_set_header Authorization "";
}
RAD

#shellcheck source=sources/functions/jackett
. /etc/swizzin/sources/functions/jackett
# on 127.0.0.1 only: its own port would skip nginx's password. It writes its config when it stops: stopped only for a change
if ! _as_user "$MASTER" jq -e '.BasePathOverride == "/jackett" and .AllowExternal == false' "$(jackett_config)" > /dev/null 2>&1; then
    isactive=$(systemctl is-active "jackett@$MASTER")
    [[ $isactive == "active" ]] && systemctl stop "jackett@$MASTER"
    # shellcheck disable=SC2154 # log is exported by globals.sh
    _jackett_set '.BasePathOverride = "/jackett" | .AllowExternal = false' || echo_warn "Could not move Jackett to 127.0.0.1 under /jackett (see $log)"
    if [[ $isactive == "active" ]]; then
        systemctl start "jackett@$MASTER"
    fi
fi
