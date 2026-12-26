#!/bin/bash

# Nginx configuration for LibreSpeed
# Author - hwcltjn

#shellcheck source=sources/functions/php
. /etc/swizzin/sources/functions/php
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

php_app_pool librespeed LibreSpeed || exit 1
# the files of an earlier install are www-data's, closed to the others
if [[ -d /srv/librespeed && $(stat -c %U /srv/librespeed) != root ]]; then root_own_tree /srv/librespeed; fi
# the site password: without it anyone could use the server's bandwidth
nginx_app_conf /etc/nginx/apps/librespeed.conf "LibreSpeed" << RAP || exit 1
$(nginx_bare_redirect librespeed)

location /librespeed {
    alias /srv/librespeed;
    auth_basic "What's the password?";
    auth_basic_user_file /etc/htpasswd;
    client_max_body_size 50M;
    client_body_buffer_size 128k;

    location ~ \.php$ {
        include snippets/fastcgi-php.conf;
        fastcgi_pass unix:/run/php-fpm-librespeed.sock;
        fastcgi_param SCRIPT_FILENAME \$request_filename;
        include fastcgi_params;
        fastcgi_param HTTP_AUTHORIZATION "";
    }
}
RAP
