#!/bin/bash
# Resilio Sync behind nginx: its own HTTPS server block on port 8888, as its web UI cannot run under a sub-path, the
# web UI itself on 127.0.0.1 only

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/btsync
. /etc/swizzin/sources/functions/btsync

# same certificate as the main site, so Let's Encrypt is reused when present
cert=$(grep -m1 -oP '^\s*ssl_certificate\s+\K[^;]+' /etc/nginx/sites-enabled/default)
key=$(grep -m1 -oP '^\s*ssl_certificate_key\s+\K[^;]+' /etc/nginx/sites-enabled/default)
# a broken server block would take the whole nginx down
if [[ -z $cert || -z $key ]]; then
    echo_error "Could not find the nginx certificate, Resilio Sync nginx config not written"
    exit 1
fi

# the web UI moves to a local port, which nginx's port 8888 replaces; kept when it is already local, unless it is 8888
listen=$(btsync_listen)
port=${listen#127.0.0.1:}
if [[ $listen == "127.0.0.1:$port" ]] && _valid_port "$port" && [[ $port != "$btsync_port" ]]; then
    # a run whose restart failed left it stopped on that port
    if systemctl -q is-enabled resilio-sync && ! systemctl -q is-active resilio-sync; then
        systemctl start resilio-sync >> "$log" 2>&1
    fi
else
    port=$(port 10001 32001)
    btsync_set_listen "127.0.0.1:${port}" || {
        echo_error "Could not move Resilio Sync's web UI to 127.0.0.1 (see $log), Resilio Sync nginx config not written"
        exit 1
    }
fi

# an empty port would take the whole nginx down
if ! _valid_port "$port"; then
    echo_error "No valid local port for Resilio Sync's web UI, Resilio Sync nginx config not written"
    exit 1
fi

master=$(_get_master_username)
# The site password in front, Resilio Sync's own login behind it: both are basic logins with the master's name and
# password, so the browser's one answer passes both. The web UI only answers HTTPS (force_https)
cat > "$btsync_nginx_conf" << NGINX
server {
$(nginx_ssl_listen "${btsync_port}")
  server_name _;
  ssl_certificate ${cert};
  ssl_certificate_key ${key};
  include snippets/ssl-params.conf;
  server_tokens off;

  auth_basic "What's the password?";
  auth_basic_user_file /etc/htpasswd.d/htpasswd.${master};

  location / {
    proxy_pass https://127.0.0.1:${port};
    proxy_http_version 1.1;
    proxy_set_header Host \$http_host;
    proxy_set_header X-Forwarded-For \$remote_addr;
    proxy_set_header X-Forwarded-Proto \$scheme;
  }
}
NGINX
nginx_site_check "$btsync_nginx_conf" "Resilio Sync" || exit 1
