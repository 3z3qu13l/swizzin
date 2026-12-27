#!/bin/bash
# Bazarr configuration for nginx
# Author: liara
# Copyright (C) 2019 Swizzin
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.

#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
user=$(_get_master_username)

# Bazarr turns config.ini into config.yaml at its first start: the install writes the ini, a Bazarr that ran has the yaml
config=/opt/bazarr/data/config
if [[ -f $config/config.ini ]]; then
    conf=$config/config.ini
    # Replace only first occurance of base_url to prevent causing issues.
    edit=(sed -e 's|ip = 0.0.0.0|ip = 127.0.0.1|' -e '/^\[general\]$/,/^\[/ s/^base_url = .*/base_url = \/bazarr/')
elif [[ -f $config/config.yaml ]]; then
    conf=$config/config.yaml
    # sonarr and radarr have their own ip and base_url: only those of the general section
    edit=(sed -e '/^general:$/,/^[^ ]/ s|^  ip: .*|  ip: 127.0.0.1|' -e '/^general:$/,/^[^ ]/ s|^  base_url: .*|  base_url: /bazarr|')
fi
# stopped only when there is something to change
if [[ -n $conf ]]; then
    nginx_rewrite_stopped bazarr "$user" "$conf" "Could not set Bazarr's address and base URL" "${edit[@]}"
fi
if [[ $conf == *.yaml ]] && ! _as_user "$user" sed -n '/^general:$/,/^[^ ]/p' "$conf" | grep -q '^  base_url: /bazarr$'; then
    echo_warn "Could not set Bazarr's base URL: set base_url to /bazarr and ip to 127.0.0.1 under general in $conf"
fi

# The login nginx asks goes on to Bazarr, whose own basic login (the master's) checks it: one prompt. Not on the API, which
# only needs the API key, but where Bazarr would check any password sent to an unknown path
nginx_login_zone
nginx_app_conf /etc/nginx/apps/bazarr.conf "Bazarr" << BAZN || exit 1
$(nginx_bare_redirect bazarr)

location /bazarr/ {
    include /etc/nginx/snippets/proxy-app.conf;
    proxy_pass http://127.0.0.1:6767/bazarr/;
    proxy_redirect off;

    auth_basic "What's the password?";
    auth_basic_user_file /etc/htpasswd.d/htpasswd.${user};

    # The API, with Bazarr's API key instead of the site password
    location /bazarr/api/ {
        auth_basic off;
        $(nginx_error_quiet)
        include /etc/nginx/snippets/proxy-app.conf;
        proxy_set_header Authorization "";
        proxy_pass http://127.0.0.1:6767/bazarr/api/;

        # its login, which takes the master's password without the API key, whatever login its settings choose
        location ~* ^/bazarr/api/system/account {
            $(nginx_login_limit login)
            proxy_pass http://127.0.0.1:6767;
        }
    }
}
BAZN
