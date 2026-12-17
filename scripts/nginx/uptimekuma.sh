#!/bin/bash
# Uptime Kuma behind nginx: its own HTTPS port, as it cannot run under a sub-path, the app on 127.0.0.1 only

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/uptimekuma
. /etc/swizzin/sources/functions/uptimekuma

port=$(uptimekuma_port)
# kept across box remove nginx, which deletes the site file
listen_port=$(nginx_own_port uptimekuma "$(nginx_conf_port "$uptimekuma_nginx_conf")" "$port")

# a broken server block would take the whole nginx down
if [[ -z $port ]] || ! head=$(nginx_ssl_server_head "$listen_port"); then
    echo_error "Could not find the Uptime Kuma port or the nginx certificate, Uptime Kuma nginx config not written"
    exit 1
fi

# no basic auth: Uptime Kuma has its own login, and its status pages, badges and push URLs are public
cat > "$uptimekuma_nginx_conf" << NGINX
server {
${head}

  location / {
    proxy_pass http://127.0.0.1:${port};
    proxy_http_version 1.1;
    # with its port: Uptime Kuma compares it to the Origin of the WebSocket
    proxy_set_header Host \$http_host;
    proxy_set_header X-Real-IP \$remote_addr;
    # the client's own address only: with Trust Proxy on, Uptime Kuma takes the first address of this header
    proxy_set_header X-Forwarded-For \$remote_addr;
    proxy_set_header X-Forwarded-Proto \$scheme;
    proxy_set_header Upgrade \$http_upgrade;
    proxy_set_header Connection \$http_connection;
  }
}
NGINX
# installed before nginx: it listened on every address
if grep -q '^Environment=UPTIME_KUMA_HOST=0.0.0.0$' "$uptimekuma_unit"; then
    sed -i 's/^Environment=UPTIME_KUMA_HOST=.*/Environment=UPTIME_KUMA_HOST=127.0.0.1/' "$uptimekuma_unit"
    systemctl daemon-reload
    systemctl -q is-active uptimekuma && systemctl restart uptimekuma
fi

# after the move to 127.0.0.1: a refused config elsewhere would otherwise leave it on every address
nginx_site_check "$uptimekuma_nginx_conf" "Uptime Kuma" || exit 1
