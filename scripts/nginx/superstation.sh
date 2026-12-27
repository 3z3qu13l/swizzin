#!/bin/bash
# Superstation behind nginx: its own HTTPS port, as it cannot run under a sub-path, the app on 127.0.0.1 only

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/superstation
. /etc/swizzin/sources/functions/superstation

port=$(superstation_port)
nginx_own_head superstation Superstation "$superstation_nginx_conf" "$port"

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
    include /etc/nginx/snippets/proxy-app.conf;
    $(nginx_error_quiet)
    # live streams and recordings: no time limit on a long watch
    proxy_read_timeout 1d;

    # its login, which it limits itself, but for each IPv6 address apart
    location ~* ^/api/login/?\$ {
      $(nginx_login_limit login)
      proxy_pass http://127.0.0.1:${port};
    }
  }
}
NGINX
