#!/bin/bash
# swizdash gets its own HTTPS port with the swizzin login

#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx

listen_port=$(grep -oP 'listen \K[0-9]+' /etc/nginx/sites-enabled/swizdash 2> /dev/null | head -1)
if [[ -z $listen_port ]]; then
    listen_port=8444
    if ss -Htln "sport = :${listen_port}" | grep -q .; then
        #shellcheck source=sources/functions/utils
        . /etc/swizzin/sources/functions/utils
        listen_port=$(port 10001 32001)
    fi
fi

# same certificate as the main site, so Let's Encrypt is reused when present
cert=$(grep -m1 -oP '^\s*ssl_certificate\s+\K[^;]+' /etc/nginx/sites-enabled/default)
key=$(grep -m1 -oP '^\s*ssl_certificate_key\s+\K[^;]+' /etc/nginx/sites-enabled/default)
master=$(_get_master_username)
# Every swizzin user logs in from 0.1.27, which shows a user their own apps only and the rest to the master.
# An older swizdash trusts whoever nginx lets in: it keeps the master's password file
# (a box install letsencrypt or nginx runs this script without upgrading swizdash).
# A version it cannot read counts as older.
logins=/etc/htpasswd.d/htpasswd.${master}
version=$(jq -r .version /opt/swizdash/package.json 2> /dev/null)
if [[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && $(printf '%s\n' 0.1.27 "$version" | sort -V | head -1) == 0.1.27 ]]; then
    logins=/etc/htpasswd
fi
# box remove nginx deletes it with /etc/nginx: written again from swizdash's own token
if [[ ! -s /etc/nginx/swizdash-token.conf ]]; then
    #shellcheck source=sources/functions/swizdash
    . /etc/swizzin/sources/functions/swizdash
    swizdash_token
fi
# a broken server block would take the whole nginx down; without the password file, nobody logs in
if [[ -z $cert || -z $key || ! -s /etc/nginx/swizdash-token.conf || -z $master || ! -f $logins ]]; then
    echo_error "Could not find the nginx certificate, the swizdash token or the password file, swizdash nginx config not written"
    exit 1
fi

cat > /etc/nginx/sites-enabled/swizdash << NGINX
# requests per address (sites-enabled is read in the http block)
limit_req_zone \$binary_remote_addr zone=swizdash:1m rate=5r/s;

server {
$(nginx_ssl_listen "${listen_port}")
  server_name _;
  ssl_certificate ${cert};
  ssl_certificate_key ${key};
  include snippets/ssl-params.conf;
  server_tokens off;

  auth_basic "What's the password?";
  auth_basic_user_file ${logins};
  # Slows down password guessing. It counts every request: an open page polls about 1 a second and loads some 20
  # files at once (hidden tabs do not poll), one or two open windows stay far below. Counting only refused logins
  # (error_page 401) would not stop guessing: nginx checks the password first, a right guess would still get through.
  limit_req zone=swizdash burst=100 nodelay;
  limit_req_status 429;

  location / {
    proxy_pass http://unix:/run/swizdash/http.sock;
    proxy_http_version 1.1;
    proxy_set_header Host \$http_host;
    proxy_set_header Authorization "";
    # who logged in, replacing any header of that name the browser sent: swizdash trusts it with the token below
    proxy_set_header X-Swizdash-User \$remote_user;
    proxy_set_header X-Real-IP \$remote_addr;
    proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto \$scheme;
    include /etc/nginx/swizdash-token.conf;
    proxy_read_timeout 180s;
  }
}
NGINX
