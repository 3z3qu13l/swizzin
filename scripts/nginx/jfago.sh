#!/usr/bin/env bash
#
# jfa-go behind nginx: on 127.0.0.1 only, under /jfa-go once its setup is done

#shellcheck source=sources/functions/jfago
. /etc/swizzin/sources/functions/jfago
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx

before=$(nginx_sum root "$jfago_nginx_dropin")$(nginx_sum jfago "$jfago_config")

# Its setup page asks no login and only answers at the root, so nginx cannot guard it: jfa-go stays off the network,
# and the admin reaches the page through an SSH tunnel. The -host flag is the only address jfa-go reads before its setup
jfago_local_only

# Set before the setup, url_base would break the setup page, which takes its links from it
if jfago_setup_done; then
    runuser -u jfago -- crudini --set "$jfago_config" ui url_base /jfa-go
fi
if [[ $(nginx_sum root "$jfago_nginx_dropin")$(nginx_sum jfago "$jfago_config") != "$before" ]]; then
    systemctl daemon-reload
    systemctl try-restart jfago
fi

# Create our nginx application conf for jfa-go
nginx_login_zone
nginx_app_conf /etc/nginx/apps/jfago.conf "jfa-go" <<- NGINXCONF || exit 1
location ^~ /jfa-go {
    proxy_pass http://127.0.0.1:8056/jfa-go;

    proxy_set_header Host \$host;
    proxy_set_header X-Real-IP \$remote_addr;
    proxy_set_header X-Forwarded-For \$remote_addr;
    proxy_set_header X-Forwarded-Proto \$scheme;
    proxy_set_header X-Forwarded-Protocol \$scheme;
    proxy_set_header X-Forwarded-Host \$http_host;
    proxy_buffering off;
    # its logins, the admin's and the users' own page, which nothing else slows down
    limit_req zone=swizzin_basic burst=10 nodelay;
    limit_req_status 429;
}
NGINXCONF
