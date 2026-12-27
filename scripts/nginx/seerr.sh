#!/bin/bash
# Seerr behind nginx: its own HTTPS port, as it cannot run under a sub-path, the site password until its setup is done

#shellcheck source=sources/functions/seerr
. /etc/swizzin/sources/functions/seerr

port=$(seerr_port)
nginx_own_head seerr Seerr "$seerr_nginx_conf" "$port"

# Until a media server is chosen, Seerr makes admin whoever signs in first, with any Jellyfin server they name: the
# master's site password stays in front, and local_guard_update keeps the other local accounts off its port. Afterwards
# Seerr's own login only, which its users and the apps calling its API with its key go through
if seerr_setup_done; then
    auth="auth_basic off;
  $(nginx_error_quiet)"
else
    auth="auth_basic \"What's the password?\";
  auth_basic_user_file /etc/htpasswd.d/htpasswd.$(_get_master_username);"
fi

nginx_login_zone
# Seerr takes the client address from X-Client-IP, then X-Forwarded-For: both are nginx's, never the client's
nginx_app_conf "$seerr_nginx_conf" "Seerr" << NGINX || exit 1
server {
${head}

  ${auth}

  location / {
    include /etc/nginx/snippets/proxy-app.conf;
    proxy_pass http://127.0.0.1:${port};
    proxy_set_header X-Client-IP \$remote_addr;
    proxy_set_header Authorization "";

    # its logins (its own, Jellyfin's, Emby's), which nothing else slows down
    location ~* ^/api/v1/auth/(local|jellyfin)/?\$ {
      $(nginx_login_limit login)
      proxy_pass http://127.0.0.1:${port};
    }
  }
}
NGINX

# once written only: after a write that failed, the timer tries again. There is none yet during an install
if [[ $auth == "auth_basic off;"* ]]; then
    systemctl disable -q --now seerr-setup.timer 2> /dev/null || true
fi
