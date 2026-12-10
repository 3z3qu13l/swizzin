#!/bin/bash

# Nginx configuration for LibreSpeed
# Author - hwcltjn

#shellcheck source=sources/functions/php
. /etc/swizzin/sources/functions/php

phpversion=$(php_service_version)
sock="php${phpversion}-fpm"
# the site password: without it anyone could use the server's bandwidth
cat > /etc/nginx/apps/librespeed.conf << RAP
location /librespeed {
    alias /srv/librespeed;
    auth_basic "What's the password?";
    auth_basic_user_file /etc/htpasswd;
    client_max_body_size 50M;
    client_body_buffer_size 128k;

    location ~ \.php$ {
        include snippets/fastcgi-php.conf;
        fastcgi_pass unix:/run/php/${sock}.sock;
        fastcgi_param SCRIPT_FILENAME \$request_filename;
        include fastcgi_params;
    }
}
RAP
