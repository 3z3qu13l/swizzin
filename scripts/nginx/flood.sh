#!/bin/bash
# nginx configuration for flood
# Author: flying_sausages

cat > /etc/nginx/apps/flood.conf << EOF
location /flood/api {
  proxy_pass http://\$remote_user.flood;
  proxy_buffering off;
  proxy_cache off;
  auth_basic "What's the password?";
  auth_basic_user_file /etc/htpasswd;
}

location /flood {
    return 302 \$scheme://\$host/flood/;
}

location /flood/ {
  alias /usr/lib/node_modules/flood/dist/assets/;
  try_files \$uri /flood/index.html;
  gzip on;
  gzip_vary on;
  gzip_proxied any;
  gzip_comp_level 6;
  gzip_types text/plain text/css text/xml application/json application/javascript image/x-icon;
}
EOF

readarray -t users < <(_get_user_list)
for user in "${users[@]}"; do
    if [[ ! -f /etc/nginx/conf.d/${user}.flood.conf ]]; then
        # read, not sourced: the user writes this file
        FLOOD_PORT=$(_as_user "$user" timeout 5 sed -n 's/^FLOOD_PORT=//p' "/home/${user}/.config/flood/env" 2> /dev/null | head -1)
        if ! _valid_port "$FLOOD_PORT"; then
            echo_warn "Could not determine flood port for ${user}, skipped"
            continue
        fi
        echo_progress_start "Creating flood nginx upstream for $user"
        cat > /etc/nginx/conf.d/${user}.flood.conf << FLUPS
upstream $user.flood {
  server 127.0.0.1:${FLOOD_PORT};
}
FLUPS
    fi
done

# back on 127.0.0.1 (Flood's default) when it was installed without nginx
if ! grep -q -- '--baseuri=/flood' /etc/systemd/system/flood@.service || grep -q -- ' --host=0\.0\.0\.0' /etc/systemd/system/flood@.service; then
    sed -i -e '/ExecStart=/ s/ --host=0\.0\.0\.0//g' -e '/ExecStart=/ {/--baseuri=\/flood/! s/$/ --baseuri=\/flood/}' /etc/systemd/system/flood@.service
    systemctl daemon-reload
fi
for u in "${users[@]}"; do
    systemctl try-restart "flood@${u}"
done
