#!/bin/bash
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
nginx_rewrite_stopped calibreweb root /etc/systemd/system/calibreweb.service "Could not move calibre-web to 127.0.0.1" \
    sed '/ExecStart=/ {/ -i 127\.0\.0\.1$/! s/$/ -i 127.0.0.1/}'

nginx_app_conf /etc/nginx/apps/calibreweb.conf "calibre-web" << EOF || exit 1
location /calibreweb {
        proxy_pass              http://127.0.0.1:8083;
        proxy_set_header        Host            \$http_host;
        proxy_set_header        X-Forwarded-For \$remote_addr;
        proxy_set_header        X-Scheme        \$scheme;
        proxy_set_header        X-Script-Name   /calibreweb;  # IMPORTANT: path has NO trailing slash
        
        $(nginx_error_quiet)

        # Add Kobo Support. See https://github.com/janeczku/calibre-web/issues/1891#issuecomment-801886803
        proxy_buffer_size       1024k;
        proxy_buffers           4 512k;
        proxy_busy_buffers_size 1024k;
}
EOF
