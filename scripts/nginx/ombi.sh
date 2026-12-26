#!/bin/bash
# Nginx configuration for Ombi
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
#shellcheck source=sources/functions/ombi
. /etc/swizzin/sources/functions/ombi

ombi_listen 127.0.0.1 /ombi || {
    echo_error "Could not write Ombi's address in ${ombi_override}"
    exit 1
}

nginx_login_zone
# no site password: Ombi's own login, the master's (its install fails when it cannot make the master its admin)
{
    nginx_bare_redirect ombi
    cat << 'RAD'
location ^~ /ombi/ {
    proxy_pass http://127.0.0.1:3000/ombi/;
    proxy_pass_header Server;
    proxy_set_header Host $http_host;
    proxy_set_header X-Forwarded-Host $server_name;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $remote_addr;
    proxy_set_header X-Forwarded-Ssl on;
    proxy_set_header X-Forwarded-Proto https;
    proxy_set_header X-Scheme $scheme;
    proxy_read_timeout  120;
    proxy_connect_timeout 10;
    proxy_http_version 1.1;
    proxy_redirect off;

    # its login, which nothing else slows down, in any case, with or without a slash, and after its base URL twice
    location ~* ^/ombi/(.*/)?api/v[^/]+/token/?$ {
        limit_req zone=swizzin_login burst=10 nodelay;
        limit_req_status 429;
        proxy_pass http://127.0.0.1:3000;
    }
}

if ($http_referer ~* /ombi/) {
    rewrite ^/dist/(.*) $scheme://$host/ombi/dist/$1 permanent;
    rewrite ^/images/(.*) $scheme://$host/ombi/images/$1 permanent;
}
RAD
} | nginx_app_conf /etc/nginx/apps/ombi.conf Ombi || exit 1
