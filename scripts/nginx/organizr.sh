#!/bin/bash
# Organizr nginx configuration
# Author: flying_sausages
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.

if [[ ! -f /install/.nginx.lock ]]; then
    echo_error "nginx does not appear to be installed, Organizr requires a webserver to function. Please install nginx first before installing this package."
    exit 1
fi
#shellcheck source=sources/functions/php
. /etc/swizzin/sources/functions/php
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx

###################################

#shellcheck source=sources/functions/organizr
. /etc/swizzin/sources/functions/organizr
php_app_pool organizr Organizr || exit 1

# no-login-limit: the master's site password covers every path, and nginx-http-auth bans who guesses it
# The master's site password in front. ORGANIZR_SETUP=<token>: while the install runs the setup itself, only its own
# request, from this server with the token, reaches it. At server level: the nested PHP location would skip its if
setup=""
auth="auth_basic \"What's the password?\"; auth_basic_user_file /etc/htpasswd.d/htpasswd.$(_get_master_username);"
if [[ -n $ORGANIZR_SETUP ]]; then
    auth="allow 127.0.0.1; allow ::1; deny all;"
    setup="set \$swizzin_organizr_setup \"\$uri:\$http_x_swizzin_setup\";
if (\$swizzin_organizr_setup ~ \"^/organizr[^:]*:(?!${ORGANIZR_SETUP}\$)\") { return 403; }"
fi

nginx_app_conf /etc/nginx/apps/organizr.conf "Organizr" << ORGNGINX || exit 1
${setup}
$(nginx_bare_redirect organizr)

location /organizr {
  ${auth}
  root /srv;
  index index.php;
  try_files \$uri \$uri/ =404;

  location ~ \.php$ {
    include snippets/fastcgi-php.conf;
    fastcgi_pass unix:/run/php-fpm-organizr.sock;
    fastcgi_param SCRIPT_FILENAME /srv\$fastcgi_script_name;
    fastcgi_param HTTP_AUTHORIZATION "";
    fastcgi_buffers 32 32k;
    fastcgi_buffer_size 32k;
  }

  location /organizr/api/v2 {
    try_files \$uri /organizr/api/v2/index.php\$is_args\$args;
  }
}

# /organizr also matches /organizr_db, Organizr's database (user hashes, API keys): never served
location ^~ /organizr_db {
  deny all;
}
ORGNGINX
# once nginx took the config that sends Organizr to its new account
organizr_own

# shellcheck disable=SC2154 # log is exported by globals.sh
reload_php_fpm || echo_warn "PHP did not reload, see $log"
