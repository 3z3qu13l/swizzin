#!/bin/bash
# Seerr behind nginx: its own HTTPS port, as it cannot run under a sub-path, the site password until its setup is done

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/seerr
. /etc/swizzin/sources/functions/seerr

port=$(seerr_port)
# kept across box remove nginx, which deletes the site file
listen_port=$(nginx_own_port seerr "$(seerr_nginx_port)" "$port")

# same certificate as the main site, so Let's Encrypt is reused when present
cert=$(grep -m1 -oP '^\s*ssl_certificate\s+\K[^;]+' /etc/nginx/sites-enabled/default)
key=$(grep -m1 -oP '^\s*ssl_certificate_key\s+\K[^;]+' /etc/nginx/sites-enabled/default)
master=$(_get_master_username)
# a broken server block would take the whole nginx down
if [[ -z $port || -z $cert || -z $key || -z $master ]]; then
    echo_error "Could not find the Seerr port, the nginx certificate or the master, Seerr nginx config not written"
    exit 1
fi

# Until a media server is chosen, Seerr makes admin whoever signs in first, with any Jellyfin server they name: the
# master's site password stays in front (local accounts still reach its port directly). Afterwards Seerr's own login only, which its users and the apps calling its
# API with its key go through
if seerr_setup_done; then
    auth="auth_basic off;"
    systemctl disable -q --now seerr-setup.timer 2> /dev/null
else
    auth="auth_basic \"What's the password?\";
  auth_basic_user_file /etc/htpasswd.d/htpasswd.${master};"
fi

# Seerr takes the client address from X-Client-IP, then X-Forwarded-For: both are nginx's, never the client's
cat > "$seerr_nginx_conf" << NGINX
server {
$(nginx_ssl_listen "${listen_port}")
  server_name _;
  ssl_certificate ${cert};
  ssl_certificate_key ${key};
  include snippets/ssl-params.conf;
  server_tokens off;

  ${auth}

  location / {
    proxy_pass http://127.0.0.1:${port};
    proxy_http_version 1.1;
    proxy_set_header Host \$http_host;
    proxy_set_header X-Client-IP \$remote_addr;
    proxy_set_header X-Forwarded-For \$remote_addr;
    proxy_set_header X-Forwarded-Proto \$scheme;
  }
}
NGINX
nginx_site_check "$seerr_nginx_conf" "Seerr" || exit 1
