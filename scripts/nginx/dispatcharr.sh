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
nginx_own_head dispatcharr Dispatcharr "$dispatcharr_nginx_conf" "$port" "$ws_port" "$(_dispatcharr_env REDIS_PORT)"

nginx_login_zone
# No basic auth: the web interface sends its own Authorization header (a JWT), which basic auth would refuse, and
# players cannot answer it. Dispatcharr checks its users itself: the interface and API need a login, Xtream Codes
# clients a user's XC password, and the M3U and EPG links answer no address until allowed in its settings
nginx_app_conf "$dispatcharr_nginx_conf" Dispatcharr << NGINX || exit 1
server {
${head}
  # for each location below. Dispatcharr's network access rules and its stream limits read the client's address in it
  include /etc/nginx/snippets/proxy-app.conf;
  proxy_set_header X-Forwarded-Port \$server_port;
  # live streams: no time limit on a long watch
  proxy_read_timeout 1d;
  proxy_send_timeout 600s;
  # redirect stream profiles answer with the provider's URL in Location, up to 8 KB: a smaller buffer gives a 502
  proxy_buffer_size 16k;
  # its default, twice the above, is more than the default proxy_buffers allow: nginx would refuse to start
  proxy_busy_buffers_size 16k;
  # Xtream Codes clients put the user's XC password in many forms of address (/live/<user>/<password>/, /<user>/<password>/,
  # player_api.php?password=): kept out of nginx's logs. Its error lines name the address too: crit leaves almost none
  access_log off;
  error_log /var/log/nginx/error.log crit;

  location / {
    proxy_pass http://127.0.0.1:${port};
  }

  # its logins, which it limits itself, but for each IPv6 address apart
  location ~ ^/api/accounts/(?:token|auth/login)/?$ {
    $(nginx_login_limit login)
    proxy_pass http://127.0.0.1:${port};
  }

  location /ws/ {
    proxy_pass http://127.0.0.1:${ws_port};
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
