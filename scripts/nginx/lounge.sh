#!/bin/bash
# Nginx configuration for The Lounge

#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx

cat > /etc/nginx/apps/lounge.conf << EOF
location /irc/ {
proxy_pass http://127.0.0.1:9000/;
proxy_http_version 1.1;
proxy_set_header Connection "upgrade";
proxy_set_header Upgrade \$http_upgrade;
proxy_set_header X-Forwarded-For \$remote_addr;
# by default nginx times out connections in one minute
proxy_read_timeout 1d;
auth_basic "What's the password?";
auth_basic_user_file /etc/htpasswd.d/htpasswd.$(_get_master_username);
}
EOF
nginx_rewrite_restart lounge lounge /opt/lounge/.thelounge/config.js "Could not move The Lounge to 127.0.0.1, it may still answer on port 9000" \
    sed -e 's/host: undefined,/host: "127.0.0.1",/g' -e 's/reverseProxy: false,/reverseProxy: true,/g'
