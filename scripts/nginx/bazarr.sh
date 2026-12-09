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

user=$(cut -d: -f1 < /root/.master.info)
isactive=$(systemctl is-active bazarr)

if [[ $isactive == "active" ]]; then
    systemctl stop bazarr
fi

cat > /etc/nginx/apps/bazarr.conf << BAZN
location /bazarr/ {
    proxy_pass              http://127.0.0.1:6767/bazarr/;
    proxy_set_header        X-Real-IP               \$remote_addr;
    proxy_set_header        Host                    \$http_host;
    proxy_set_header        X-Forwarded-For         \$proxy_add_x_forwarded_for;
    proxy_set_header        X-Forwarded-Proto       \$scheme;
    proxy_http_version      1.1;
    proxy_set_header        Upgrade                 \$http_upgrade;
    proxy_set_header        Connection              "Upgrade";
    proxy_redirect off;

    auth_basic              "What's the password?";
    auth_basic_user_file    /etc/htpasswd.d/htpasswd.${user};
    
    # The API, with Bazarr's API key instead of the site password
    location /bazarr/api/ {
        auth_basic off;
        proxy_pass http://127.0.0.1:6767/bazarr/api/;
    }
}

BAZN

# Bazarr turns config.ini into config.yaml at its first start: the install writes the ini, a Bazarr that ran has the yaml
config=/opt/bazarr/data/config
if [[ -f $config/config.ini ]]; then
    # Replace only first occurance of base_url to prevent causing issues.
    _rewrite_file "$user" "$config/config.ini" sed -e 's|ip = 0.0.0.0|ip = 127.0.0.1|' -e '/^\[general\]$/,/^\[/ s/^base_url = .*/base_url = \/bazarr/' ||
        echo_warn "Could not set Bazarr's address and base URL (see $log)"
elif [[ -f $config/config.yaml ]]; then
    # sonarr and radarr have their own ip and base_url: only those of the general section
    if ! runuser -u "$user" -- sed -i -e '/^general:$/,/^[^ ]/ s|^  ip: .*|  ip: 127.0.0.1|' \
        -e '/^general:$/,/^[^ ]/ s|^  base_url: .*|  base_url: /bazarr|' "$config/config.yaml" ||
        ! runuser -u "$user" -- sed -n '/^general:$/,/^[^ ]/p' "$config/config.yaml" | grep -q '^  base_url: /bazarr$'; then
        echo_warn "Could not set Bazarr's base URL: set base_url to /bazarr and ip to 127.0.0.1 under general in $config/config.yaml"
    fi
fi

if [[ $isactive == "active" ]]; then
    systemctl start bazarr
fi
