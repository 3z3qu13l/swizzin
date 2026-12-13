#!/bin/bash
# Nginx conf for *Arr
# Flying sausages 2020
# Refactored by Bakerboy448 2021
#shellcheck source=sources/functions/servarr
. /etc/swizzin/sources/functions/servarr
app_name="lidarr"
master=$(_get_master_username)

app_port="8686"
app_sslport="7979"
app_baseurl="$app_name"
app_branch="master"

echo_log_only "Installing nginx config"
cat > /etc/nginx/apps/$app_name.conf << ARRNGINX
location ^~ /$app_baseurl {
    proxy_pass http://127.0.0.1:$app_port;
    proxy_set_header Host \$host;
    proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Host \$host;
    proxy_set_header X-Forwarded-Proto \$scheme;
    proxy_redirect off;
    proxy_http_version 1.1;
    proxy_set_header Upgrade \$http_upgrade;
    proxy_set_header Connection \$http_connection;

    auth_basic "What's the password?";
    auth_basic_user_file /etc/htpasswd.d/htpasswd.${master};
}

# The API, with the app's API key instead of the site password
location ^~ /$app_baseurl/api/ {
    auth_basic off;
    proxy_pass http://127.0.0.1:$app_port;
    # Extend read timeout to allow long "Interactive Searches" to complete
    proxy_read_timeout 900;
}

# The calendar feed, with the app's API key instead of the site password
location ^~ /$app_baseurl/feed/v1/calendar/ {
    auth_basic off;
    proxy_pass http://127.0.0.1:$app_port;
}
ARRNGINX

servarr_nginx_config "$app_name" "$app_port" "$app_sslport" "$app_branch" info
