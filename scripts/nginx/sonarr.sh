#!/bin/bash
# Nginx conf for *Arr
# Flying sausages 2020
# Refactored by Bakerboy448 2021
# Refactored by Brett 2023
#shellcheck source=sources/functions/servarr
. /etc/swizzin/sources/functions/servarr
master=$(_get_master_username)
app_name="sonarr"

SONARR_OWNER=$(servarr_owner "$app_name")
user="$SONARR_OWNER"

app_port="8989"
app_sslport="9898"
app_configdir="/home/$user/.config/${app_name^}"
app_baseurl="$app_name"
app_servicefile="${app_name}.service"
app_branch="main"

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
location ^~ /$app_baseurl/feed/v3/calendar/ {
    auth_basic off;
    proxy_pass http://127.0.0.1:$app_port;
}
ARRNGINX

apikey=$(servarr_config "$app_name" | xml_value ApiKey)
# written back into config.xml: only the 32 hex characters the app makes, else the app makes a new key
[[ $apikey =~ ^[0-9a-f]{32}$ ]] || apikey=

# the master's login in the app too: other local accounts reach 127.0.0.1 without going through nginx. A login already
# on (swizzin's or the admin's) is kept
auth=$(servarr_login_method "$app_name")
if [[ $auth != Forms && $auth != Basic ]]; then
    auth=Forms
    if ! servarr_set_login "$app_name" "$master" "$(_get_user_password "$master")"; then
        auth=None
        echo_warn "${app_name^} has no login of its own (see $log): any local account can open it on 127.0.0.1. Set one in its Settings > General"
    fi
fi

config=$(
    cat << ARRCONFIG
<Config>
  <LogLevel>info</LogLevel>
  <UpdateMechanism>BuiltIn</UpdateMechanism>
  <BindAddress>127.0.0.1</BindAddress>
  <Port>$app_port</Port>
  <SslPort>$app_sslport</SslPort>
  <EnableSsl>False</EnableSsl>
  <LaunchBrowser>False</LaunchBrowser>
  <ApiKey>${apikey}</ApiKey>
  <AuthenticationMethod>${auth}</AuthenticationMethod>
  <AuthenticationRequired>Enabled</AuthenticationRequired>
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
    printf '%s\n' "$config" | runuser -u "$user" -- tee "$app_configdir"/config.xml > /dev/null
    if [[ $wasActive == "active" ]]; then
        systemctl start "$app_servicefile" -q
    fi
fi
