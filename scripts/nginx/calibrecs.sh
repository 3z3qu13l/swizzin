#!/usr/bin/env bash

cat > /etc/nginx/apps/calibrecs.conf << EOF
proxy_set_header X-Forwarded-For \$remote_addr;
location /calibrecs/ {
    proxy_buffering         off;
    proxy_pass              http://127.0.0.1:8089\$request_uri;
    auth_basic              "What's the password?";
    auth_basic_user_file    /etc/htpasswd;
}
location /calibrecs {
    # we need a trailing slash for the Application Cache to work
    rewrite                 /calibrecs /calibrecs/ permanent;
}
EOF

# Basic login: nginx passes on the one it asked, which the content server checks against its own accounts, so the
# browser asks once. What an earlier run added goes first, --enable-local-write included: it let any local account
# change the library without a login
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
before=$(nginx_sum root /etc/systemd/system/calibrecs.service)
sed -E -e '/ExecStart=/ s/ --listen-on 127\.0\.0\.1 --url-prefix \/calibrecs( --enable-local-write| --auth-mode basic)?//g' \
    -e '/ExecStart=/ s/$/ --listen-on 127.0.0.1 --url-prefix \/calibrecs --auth-mode basic/' -i /etc/systemd/system/calibrecs.service

if [[ $(nginx_sum root /etc/systemd/system/calibrecs.service) != "$before" ]]; then
    systemctl daemon-reload
    systemctl try-restart calibrecs
fi
