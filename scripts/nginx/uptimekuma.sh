#!/bin/bash
# Uptime Kuma behind nginx: its own HTTPS port, as it cannot run under a sub-path, the app on 127.0.0.1 only

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/uptimekuma
. /etc/swizzin/sources/functions/uptimekuma

port=$(uptimekuma_port)
nginx_own_head uptimekuma "Uptime Kuma" "$uptimekuma_nginx_conf" "$port"

# installed before nginx: it listened on every address
nginx_rewrite_stopped uptimekuma root "$uptimekuma_unit" "Could not move Uptime Kuma to 127.0.0.1" \
    sed 's/^Environment=UPTIME_KUMA_HOST=0\.0\.0\.0$/Environment=UPTIME_KUMA_HOST=127.0.0.1/'

nginx_login_zone
# no basic auth: Uptime Kuma has its own login, and its status pages, badges and push URLs are public
nginx_app_conf "$uptimekuma_nginx_conf" "Uptime Kuma" << NGINX || exit 1
server {
${head}

  location / {
    proxy_pass http://127.0.0.1:${port};
    include /etc/nginx/snippets/proxy-app.conf;
    $(nginx_error_quiet)

    # it takes the password too, without the limit of the login page
    location ~* ^/metrics {
      $(nginx_login_limit basic)
      proxy_pass http://127.0.0.1:${port};
    }
  }
}
NGINX
