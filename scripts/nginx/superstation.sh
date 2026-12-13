#!/bin/bash
# Superstation behind nginx: its own HTTPS port, as it cannot run under a sub-path, the app on 127.0.0.1 only

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/superstation
. /etc/swizzin/sources/functions/superstation

port=$(superstation_port)
# kept across box remove nginx, which deletes the site file
listen_port=$(nginx_own_port superstation "$(superstation_nginx_port)" "$port")

# same certificate as the main site, so Let's Encrypt is reused when present
cert=$(grep -m1 -oP '^\s*ssl_certificate\s+\K[^;]+' /etc/nginx/sites-enabled/default)
key=$(grep -m1 -oP '^\s*ssl_certificate_key\s+\K[^;]+' /etc/nginx/sites-enabled/default)
# a broken server block would take the whole nginx down
if [[ -z $port || -z $cert || -z $key ]]; then
    echo_error "Could not find the Superstation port or the nginx certificate, Superstation nginx config not written"
    exit 1
fi

# no basic auth: Superstation has its own site password, and TVs and players fetch its signed stream links
cat > "$superstation_nginx_conf" << NGINX
server {
$(nginx_ssl_listen "${listen_port}")
  server_name _;
  ssl_certificate ${cert};
  ssl_certificate_key ${key};
  include snippets/ssl-params.conf;
  server_tokens off;

  location / {
    proxy_pass http://127.0.0.1:${port};
    proxy_http_version 1.1;
    proxy_set_header Host \$http_host;
    proxy_set_header X-Real-IP \$remote_addr;
    # the client's own address only: Superstation limits sign-in attempts by the address it reads here
    proxy_set_header X-Forwarded-For \$remote_addr;
    proxy_set_header X-Forwarded-Proto \$scheme;
    proxy_set_header Upgrade \$http_upgrade;
    proxy_set_header Connection \$http_connection;
    # live streams and recordings: no buffering, no time limit on a long watch
    proxy_buffering off;
    proxy_read_timeout 1d;
    client_max_body_size 0;
  }
}
NGINX
# installed before nginx: it listened on every address and did not trust the forwarded client address
if grep -q '^Environment=HOST=0.0.0.0$' "$superstation_unit"; then
    sed -i -e 's/^Environment=HOST=.*/Environment=HOST=127.0.0.1/' \
        -e 's/^Environment=TRUST_PROXY=.*/Environment=TRUST_PROXY=1/' "$superstation_unit"
    systemctl daemon-reload
    systemctl -q is-active superstation && systemctl restart superstation
fi

# after the move to 127.0.0.1: a refused config elsewhere would otherwise leave it on every address
nginx_site_check "$superstation_nginx_conf" "Superstation" || exit 1
