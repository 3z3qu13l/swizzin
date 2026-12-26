#!/bin/bash
# nginx configuration for flood
# Author: flying_sausages

#shellcheck source=sources/functions/flood
. /etc/swizzin/sources/functions/flood
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx

readarray -t users < <(_get_user_list)
# written each time: it follows a port changed since
for user in "${users[@]}"; do
    if ! FLOOD_PORT=$(flood_port "$user"); then
        echo_warn "Could not determine flood port for ${user}, skipped"
        continue
    fi
    cat > "$(_user_nginx_conf "$user" flood)" << FLUPS
upstream $user.flood {
  server 127.0.0.1:${FLOOD_PORT};
}
FLUPS
done

# back on 127.0.0.1 (Flood's default) when it was installed without nginx
if ! grep -q -- '--baseuri=/flood' "$flood_unit" || grep -q -- ' --host=0\.0\.0\.0' "$flood_unit"; then
    sed -i -e '/ExecStart=/ s/ --host=0\.0\.0\.0//g' -e '/ExecStart=/ {/--baseuri=\/flood/! s/$/ --baseuri=\/flood/}' "$flood_unit"
    systemctl daemon-reload
    for u in "${users[@]}"; do
        systemctl try-restart "flood@${u}"
    done
fi

assets=${flood_dir}/node_modules/flood/dist/assets
nginx_app_conf /etc/nginx/apps/flood.conf "Flood" << EOF || exit 1
location /flood/api {
  proxy_pass http://\$remote_user.flood;
  proxy_set_header X-Forwarded-For \$remote_addr;
  proxy_buffering off;
  proxy_cache off;
  auth_basic "What's the password?";
  auth_basic_user_file /etc/htpasswd;
  proxy_set_header Authorization "";
}

$(nginx_bare_redirect flood)

location /flood/ {
  alias ${assets}/;
  try_files \$uri /flood/index.html;
  gzip on;
  gzip_vary on;
  gzip_proxied any;
  gzip_comp_level 6;
  gzip_types text/plain text/css text/xml application/json application/javascript image/x-icon;
}
EOF
