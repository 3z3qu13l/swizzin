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
listen_port=$(nginx_own_port superstation "$(nginx_conf_port "$superstation_nginx_conf")" "$port")

# a broken server block would take the whole nginx down
if [[ -z $port ]] || ! head=$(nginx_ssl_server_head "$listen_port"); then
    echo_error "Could not find the Superstation port or the nginx certificate, Superstation nginx config not written"
    exit 1
fi

# installed before nginx: it listened on every address and did not trust the forwarded client address
if grep -q '^Environment=HOST=0.0.0.0$' "$superstation_unit"; then
    nginx_rewrite_stopped superstation root "$superstation_unit" "Could not move Superstation to 127.0.0.1" \
        sed -e 's/^Environment=HOST=.*/Environment=HOST=127.0.0.1/' -e 's/^Environment=TRUST_PROXY=.*/Environment=TRUST_PROXY=1/'
fi

nginx_login_zone
# no basic auth: Superstation has its own site password, and TVs and players fetch its signed stream links
nginx_app_conf "$superstation_nginx_conf" "Superstation" << NGINX || exit 1
server {
${head}

  # Superstation reads what follows // as a host, and a backslash as /: its login, written so, would not match the location below
  if (\$request_uri ~ "^//|^[^?]*\x5C") {
    return 400;
  }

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

    # its login, which it limits itself, but for each IPv6 address apart
    location ~* ^/api/login/?\$ {
      $(nginx_login_limit login)
      proxy_pass http://127.0.0.1:${port};
    }
  }
}
NGINX
