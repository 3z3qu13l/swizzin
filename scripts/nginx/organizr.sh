#!/bin/bash
# ruTorrent installation and nginx configuration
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
#shellcheck source=sources/functions/organizr
. /etc/swizzin/sources/functions/organizr

###################################

phpv=$(php_service_version)
sock="php${phpv}-fpm"

# Until its setup is done, the master's site password stays in front. --setup: while the install runs the setup
# itself, only the server reaches it
auth=""
if [[ $1 == --setup ]]; then
    auth="allow 127.0.0.1; allow ::1; deny all;"
elif ! organizr_setup_done; then
    auth="auth_basic \"What's the password?\"; auth_basic_user_file /etc/htpasswd.d/htpasswd.$(_get_master_username);"
fi

cat > /etc/nginx/apps/organizr.conf << ORGNGINX
location /organizr {
  ${auth}
  root /srv;
  index index.php;
  try_files \$uri \$uri/ =404;

  location ~ \.php$ {
    include snippets/fastcgi-php.conf;
    fastcgi_pass unix:/run/php/$sock.sock;
    fastcgi_param SCRIPT_FILENAME /srv\$fastcgi_script_name;
    fastcgi_buffers 32 32k;
    fastcgi_buffer_size 32k;
  }

  location /organizr/api/v2 {
    try_files \$uri /organizr/api/v2/index.php\$is_args\$args;
  }
}
ORGNGINX

reload_php_fpm

# the install writes this conf before its clone
[[ -d /srv/organizr ]] && chown -R www-data:www-data /srv/organizr
