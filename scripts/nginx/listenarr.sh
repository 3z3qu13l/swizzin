#!/bin/bash
# Listenarr behind nginx: its own HTTPS port, as it cannot run under a sub-path, the app on 127.0.0.1 only

#shellcheck source=sources/functions/listenarr
. /etc/swizzin/sources/functions/listenarr

port=$(listenarr_port)
nginx_own_head listenarr Listenarr "$listenarr_nginx_conf" "$port"

master=$(_get_master_username)
# installed before nginx: it listened on every address
nginx_rewrite_stopped listenarr root "$listenarr_unit" "Could not move Listenarr to 127.0.0.1" \
    sed 's|^Environment=ASPNETCORE_URLS=http://0\.0\.0\.0:|Environment=ASPNETCORE_URLS=http://127.0.0.1:|'

# The site password in front, Listenarr's own login behind it: Listenarr turns its login off when its config.json
# is missing or damaged, and from its settings. Its login is a cookie: nginx keeps the site password, which the
# browser sends on every path, from it, API included. The API takes Listenarr's API key instead of the site password, except
# its routes open without a key (login, session, status), matched case-insensitively as ASP.NET routes them.
# no-login-limit: its API takes the key only, its login route asks for the site password
# X-Forwarded-For is required: Listenarr trusts callers from 127.0.0.1 more (its [LocalOrAdmin] diagnostics,
# secrets left unredacted), though its login or API key still applies to them while AuthenticationRequired is on
nginx_app_conf "$listenarr_nginx_conf" "Listenarr" << NGINX || exit 1
server {
${head}

  auth_basic "What's the password?";
  auth_basic_user_file /etc/htpasswd.d/htpasswd.${master};
  proxy_set_header Authorization "";

  include /etc/nginx/snippets/proxy-app.conf;
  proxy_set_header X-Forwarded-Host \$http_host;

  location / {
    proxy_pass http://127.0.0.1:${port};
  }

  location ^~ /api/ {
    auth_basic off;
    $(nginx_error_quiet)
    proxy_pass http://127.0.0.1:${port};

    location ~* ^/api/(v[^/]+/)?(account|antiforgery|configuration/bootstrap|configuration/apikey/generate-initial|system/ready)(/|\$) {
      # with its wrong passwords, for fail2ban
      error_log /var/log/nginx/error.log;
      auth_basic "What's the password?";
      proxy_pass http://127.0.0.1:${port};
    }
  }
}
NGINX
