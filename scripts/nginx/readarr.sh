#!/bin/bash
# Nginx conf for *Arr
# Flying sausages 2020
# Refactored by Bakerboy448 2021
#shellcheck source=sources/functions/servarr
. /etc/swizzin/sources/functions/servarr
master=$(_get_master_username)
app_name="readarr"

READARR_OWNER=$(servarr_owner "$app_name")
user="$READARR_OWNER"

app_port="8787"
app_sslport="6868"
app_configdir="/home/$user/.config/${app_name^}"
app_baseurl="$app_name"
app_servicefile="${app_name}.service"
app_branch="develop"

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
}

# The calendar feed, with the app's API key instead of the site password
location ^~ /$app_baseurl/feed/v1/calendar/ {
    auth_basic off;
    proxy_pass http://127.0.0.1:$app_port;
}
ARRNGINX

apikey=$(servarr_config "$app_name" | xml_value ApiKey)
# written back into config.xml: only the 32 hex characters the app makes, else the app makes a new key
[[ $apikey =~ ^[0-9a-f]{32}$ ]] || apikey=
# a login the admin set is kept: swizzin gives Readarr none
auth=$(servarr_login_method "$app_name")

# Set to Debug as this is alpha software
# ToDo: Logs back to Info
config=$(
    cat << ARRCONFIG
<Config>
  <LogLevel>trace</LogLevel>
  <UpdateMechanism>BuiltIn</UpdateMechanism>
  <BindAddress>127.0.0.1</BindAddress>
  <Port>$app_port</Port>
  <SslPort>$app_sslport</SslPort>
  <EnableSsl>False</EnableSsl>
  <LaunchBrowser>False</LaunchBrowser>
  <ApiKey>${apikey}</ApiKey>
  <AuthenticationMethod>${auth:-None}</AuthenticationMethod>
  <UrlBase>$app_baseurl</UrlBase>
  <Branch>$app_branch</Branch>
</Config>
ARRCONFIG
)

# written only when one of these lines is missing from config.xml (the settings the app adds itself call for no
# restart). The app writes config.xml when it stops: stopped only then
if grep -qvxF -f <(servarr_config "$app_name") <<< "$config"; then
    wasActive=$(systemctl is-active $app_servicefile)
    if [[ $wasActive == "active" ]]; then
        echo_log_only "Stopping $app_name"
        systemctl stop -q "$app_servicefile"
    fi
    # as the owner: root would follow a link planted in place of config.xml
    printf '%s\n' "$config" | _as_user "$user" tee "$app_configdir"/config.xml > /dev/null
    if [[ $wasActive == "active" ]]; then
        systemctl start "$app_servicefile" -q
    fi
fi
