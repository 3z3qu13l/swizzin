#!/bin/bash
# Listenarr behind nginx: its own HTTPS port, as it cannot run under a sub-path, the app on 127.0.0.1 only

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/listenarr
. /etc/swizzin/sources/functions/listenarr

port=$(listenarr_port)
# kept across box remove nginx, which deletes the site file
listen_port=$(nginx_own_port listenarr "$(listenarr_nginx_port)" "$port")

# same certificate as the main site, so Let's Encrypt is reused when present
cert=$(grep -m1 -oP '^\s*ssl_certificate\s+\K[^;]+' /etc/nginx/sites-enabled/default)
key=$(grep -m1 -oP '^\s*ssl_certificate_key\s+\K[^;]+' /etc/nginx/sites-enabled/default)
# a broken server block would take the whole nginx down
if [[ -z $port || -z $cert || -z $key ]]; then
    echo_error "Could not find the Listenarr port or the nginx certificate, Listenarr nginx config not written"
    exit 1
fi

master=$(_get_master_username)
# The site password in front, Listenarr's own login behind it: Listenarr turns its login off when its config.json
# is missing or damaged, and from its settings. Its login is a cookie: the browser's Authorization header for the
# site password does not get in its way. The API takes Listenarr's API key instead of the site password, except
# its routes open without a key (login, session, status), matched case-insensitively as ASP.NET routes them.
# X-Forwarded-For is required: Listenarr trusts callers from 127.0.0.1 more (its [LocalOrAdmin] diagnostics,
# secrets left unredacted), though its login or API key still applies to them while AuthenticationRequired is on
cat > "$listenarr_nginx_conf" << NGINX
server {
$(nginx_ssl_listen "${listen_port}")
  server_name _;
  ssl_certificate ${cert};
  ssl_certificate_key ${key};
  include snippets/ssl-params.conf;
  server_tokens off;

  auth_basic "What's the password?";
  auth_basic_user_file /etc/htpasswd.d/htpasswd.${master};

  proxy_http_version 1.1;
  proxy_set_header Host \$http_host;
  proxy_set_header X-Forwarded-Host \$http_host;
  proxy_set_header X-Forwarded-For \$remote_addr;
  proxy_set_header X-Forwarded-Proto \$scheme;
  proxy_set_header Upgrade \$http_upgrade;
  proxy_set_header Connection \$http_connection;

  location / {
    proxy_pass http://127.0.0.1:${port};
  }

  location ^~ /api/ {
    auth_basic off;
    proxy_pass http://127.0.0.1:${port};

    location ~* ^/api/(v[^/]+/)?(account|antiforgery|configuration/bootstrap|configuration/apikey/generate-initial|system/ready)(/|\$) {
      auth_basic "What's the password?";
      proxy_pass http://127.0.0.1:${port};
    }
  }
}
NGINX
# installed before nginx: it listened on every address
if grep -q '^Environment=ASPNETCORE_URLS=http://0.0.0.0:' "$listenarr_unit"; then
    sed -i 's|^Environment=ASPNETCORE_URLS=http://0.0.0.0:|Environment=ASPNETCORE_URLS=http://127.0.0.1:|' "$listenarr_unit"
    systemctl daemon-reload
    systemctl -q is-active listenarr && systemctl restart listenarr
fi

# after the move to 127.0.0.1: a refused config elsewhere would otherwise leave it on every address
nginx_site_check "$listenarr_nginx_conf" "Listenarr" || exit 1
