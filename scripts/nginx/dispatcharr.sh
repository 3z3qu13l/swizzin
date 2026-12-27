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
# Its images are open to anyone in Dispatcharr itself: a copy kept for all gives nothing away
nginx_app_conf "$dispatcharr_nginx_conf" Dispatcharr << NGINX || exit 1
# the logos and posters, fetched from the provider: without a cache, each visit would fetch them all again, through the
# one worker that also carries the live streams
proxy_cache_path ${dispatcharr_image_cache} levels=1:2 keys_zone=dispatcharr_images:10m inactive=14d max_size=512m use_temp_path=off;
# a poster's address changes at each refresh of the guide, not its version. Any other query keeps its own address
map \$args \$dispatcharr_poster_key {
  "~^v=(?<dispatcharr_poster_v>[0-9a-f]{12})\$" \$dispatcharr_poster_v;
  default \$uri\$is_args\$args;
}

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

  # without their last slash too: some players take it off. The rewrite always matches: Dispatcharr gets the
  # very address the copy is kept under, cleaned up by nginx, never the one the visitor wrote
  location ~ ^/api/(?:channels/logos/\d+/cache|vod/vodlogos/\d+/cache|vod/(?:movies|series|episodes)/\d+/image)/?$ {
    rewrite ^(.*?)/?$ \$1/ break;
    proxy_pass http://127.0.0.1:${port};
    proxy_cache dispatcharr_images;
    proxy_cache_key \$uri\$is_args\$args;
    # whatever the provider says of its image
    proxy_ignore_headers Cache-Control Expires;
    proxy_cache_valid 200 24h;
    proxy_cache_valid 404 1m;
    proxy_cache_use_stale error timeout updating;
    # nginx caches nothing without it
    proxy_buffering on;
    # not the day of the live streams: the copy kept is then served
    proxy_read_timeout 60s;
  }

  location ~ ^/api/epg/programs/\d+/poster/?$ {
    rewrite ^(.*?)/?$ \$1/ break;
    proxy_pass http://127.0.0.1:${port};
    proxy_cache dispatcharr_images;
    proxy_cache_key poster:\$dispatcharr_poster_key;
    # no 404: the provider's come and go. Its Vary would keep one copy per kind of browser
    proxy_cache_valid 200 14d;
    proxy_ignore_headers Cache-Control Expires Vary;
    # a guide asks for all of them at once: one fetch for each, up to 25 seconds long
    proxy_cache_lock on;
    proxy_cache_lock_timeout 30s;
    proxy_cache_lock_age 30s;
    proxy_cache_use_stale error timeout updating;
    proxy_buffering on;
    # not the day of the live streams: the copy kept is then served
    proxy_read_timeout 60s;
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
