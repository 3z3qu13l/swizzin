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
listen_port=$(nginx_own_port seerr "$(nginx_conf_port "$seerr_nginx_conf")" "$port")

master=$(_get_master_username)
# a broken server block would take the whole nginx down
if [[ -z $port || -z $master ]] || ! head=$(nginx_ssl_server_head "$listen_port"); then
    echo_error "Could not find the Seerr port, the nginx certificate or the master, Seerr nginx config not written"
    exit 1
fi

# Until a media server is chosen, Seerr makes admin whoever signs in first, with any Jellyfin server they name: the
# master's site password stays in front, and local_guard_update keeps the other local accounts off its port. Afterwards
# Seerr's own login only, which its users and the apps calling its API with its key go through
if seerr_setup_done; then
    auth="auth_basic off;"
    systemctl disable -q --now seerr-setup.timer 2> /dev/null
else
    auth="auth_basic \"What's the password?\";
  auth_basic_user_file /etc/htpasswd.d/htpasswd.${master};"
fi

nginx_login_zone
# Seerr takes the client address from X-Client-IP, then X-Forwarded-For: both are nginx's, never the client's
nginx_app_conf "$seerr_nginx_conf" "Seerr" << NGINX || exit 1
server {
${head}

  ${auth}

  location / {
    proxy_pass http://127.0.0.1:${port};
    proxy_http_version 1.1;
    proxy_set_header Host \$http_host;
    proxy_set_header X-Client-IP \$remote_addr;
    proxy_set_header X-Forwarded-For \$remote_addr;
    proxy_set_header X-Forwarded-Proto \$scheme;
    proxy_set_header Authorization "";

    # its logins (its own, Jellyfin's, Emby's), which nothing else slows down
    location ~* ^/api/v1/auth/(local|jellyfin)/?\$ {
      limit_req zone=swizzin_login burst=10 nodelay;
      limit_req_status 429;
      proxy_pass http://127.0.0.1:${port};
    }
  }
}
NGINX
