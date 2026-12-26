#!/bin/bash
# Nginx configuration for The Lounge

#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/lounge
. /etc/swizzin/sources/functions/lounge

nginx_rewrite_restart lounge lounge "$lounge_home/config.js" "Could not move The Lounge to 127.0.0.1, it may still answer on port 9000" \
    sed -E -e 's/^(\s*)host: undefined,/\1host: "127.0.0.1",/' -e 's/^(\s*)reverseProxy: false,/\1reverseProxy: true,/'
# both the short config.js of new installs and the full one of older installs have these lines, unless edited by hand
if ! _as_user lounge grep -qE '^\s*host: "127\.0\.0\.1",' "$lounge_home/config.js" ||
    ! _as_user lounge grep -qE '^\s*reverseProxy: true,' "$lounge_home/config.js"; then
    echo_warn "Set host: \"127.0.0.1\" and reverseProxy: true in ${lounge_home}/config.js, then systemctl restart lounge: The Lounge may still answer on port 9000"
fi

nginx_app_conf /etc/nginx/apps/lounge.conf "The Lounge" << EOF || exit 1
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
proxy_set_header Authorization "";
}
EOF
