#!/bin/bash
# Dispatcharr behind nginx: its own HTTPS port, as it cannot run under a sub-path and IPTV clients need its root
# paths (/player_api.php, /live/..., /output/...)

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/dispatcharr
. /etc/swizzin/sources/functions/dispatcharr

port=$(dispatcharr_port)
ws_port=$(_dispatcharr_env DISPATCHARR_WS_PORT)
listen_port=$(dispatcharr_nginx_port)
# the app's own ports are free until it starts
while [[ -z $listen_port || $listen_port == "$port" || $listen_port == "$ws_port" || $listen_port == "$(_dispatcharr_env REDIS_PORT)" ]]; do
    listen_port=$(port 10001 32001)
done

# same certificate as the main site, so Let's Encrypt is reused when present
cert=$(grep -m1 -oP '^\s*ssl_certificate\s+\K[^;]+' /etc/nginx/sites-enabled/default)
key=$(grep -m1 -oP '^\s*ssl_certificate_key\s+\K[^;]+' /etc/nginx/sites-enabled/default)
# a broken server block would take the whole nginx down
if [[ -z $port || -z $ws_port || -z $cert || -z $key ]]; then
    echo_error "Could not find the Dispatcharr ports or the nginx certificate, Dispatcharr nginx config not written"
    exit 1
fi

# No basic auth: the web interface sends its own Authorization header (a JWT), which basic auth would refuse, and
# players cannot answer it. Dispatcharr checks its users itself: the interface and API need a login, Xtream Codes
# clients a user's XC password, and the M3U and EPG links answer local networks only until allowed in its settings
cat > "$dispatcharr_nginx_conf" << NGINX
server {
$(nginx_ssl_listen "${listen_port}")
  server_name _;
  ssl_certificate ${cert};
  ssl_certificate_key ${key};
  include snippets/ssl-params.conf;
  server_tokens off;
  client_max_body_size 0;
  # redirect stream profiles answer with the provider's URL in Location, up to 8 KB: a smaller buffer gives a 502
  proxy_buffer_size 16k;
  # its default, twice the above, is more than the default proxy_buffers allow: nginx would refuse to start
  proxy_busy_buffers_size 16k;

  # the client's own address only: Dispatcharr's network access rules and its stream limits read it here
  proxy_set_header Host \$http_host;
  proxy_set_header X-Real-IP \$remote_addr;
  proxy_set_header X-Forwarded-For \$remote_addr;
  proxy_set_header X-Forwarded-Proto \$scheme;
  proxy_set_header X-Forwarded-Port \$server_port;

  location / {
    proxy_pass http://127.0.0.1:${port};
    proxy_http_version 1.1;
    # live streams: no buffering, no time limit on a long watch
    proxy_buffering off;
    proxy_read_timeout 1d;
    proxy_send_timeout 600s;
  }

  location /ws/ {
    proxy_pass http://127.0.0.1:${ws_port};
    proxy_http_version 1.1;
    # a location that sets headers inherits none from the server
    proxy_set_header Host \$http_host;
    proxy_set_header X-Real-IP \$remote_addr;
    proxy_set_header X-Forwarded-For \$remote_addr;
    proxy_set_header X-Forwarded-Proto \$scheme;
    proxy_set_header X-Forwarded-Port \$server_port;
    proxy_set_header Upgrade \$http_upgrade;
    proxy_set_header Connection "Upgrade";
    proxy_read_timeout 1d;
  }

  location /static/ {
    root ${dispatcharr_current};
  }

  location /assets/ {
    root ${dispatcharr_current}/static;
  }

  # Django's admin pages have their own login, without the interface's limits: upstream closes them too. The
  # Xtream Codes stream path of a user named admin, /admin/<password>/<channel>, stays open
  location ~ ^/admin(?!/[^/]+/[^/]+/?$)(?:/|$) {
    return 301 /login;
  }
}
NGINX

# a server block nginx refuses would stop every app at its next reload
if ! nginx -t >> "$log" 2>&1; then
    rm -f "$dispatcharr_nginx_conf"
    echo_error "nginx refused the Dispatcharr config (see $log), not written"
    exit 1
fi
