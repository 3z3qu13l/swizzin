#!/bin/bash
#
# [Quick Box :: Install Jackett package]
#
# LOCAL REPOS
# Local _ packages   :   /etc/QuickBox/packages
# Author             :   QuickBox.IO | d2dyno
# URL                :   https://quickbox.io
#
# QuickBox Copyright (C) 2017 QuickBox.io
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

username=$(_get_master_username)
case "$(_os_arch)" in
    amd64)
        arch='AMDx64'
        ;;
    arm64)
        arch="ARM64"
        ;;
    *)
        echo_error "$(_os_arch) is not supported by Jackett"
        exit 1
        ;;
esac

version=$(github_latest_version "Jackett/Jackett") || {
    echo_error "Failed to query GitHub for the latest Jackett version"
    exit 1
}
password=$(_get_user_password "$username")
if [[ -z $password ]]; then
    echo_error "No password found for ${username}: Jackett would have no admin password"
    exit 1
fi

echo_progress_start "Installing Jackett dependencies..."
apt_install_icu
echo_progress_done

echo_progress_start "Downloading and extracting jackett"
jackett_dir=$(mktemp -d) || exit 1
tmp_cleanup_add "$jackett_dir"
url="https://github.com/Jackett/Jackett/releases/download/${version}/Jackett.Binaries.Linux${arch}.tar.gz"
if ! wget --timeout=30 --tries=3 -O "$jackett_dir/jackett.tar.gz" "$url" >> "$log" 2>&1; then
    echo_error "Could not download Jackett ${version} (see $log)"
    exit 1
fi
if ! release_digest_ok "$jackett_dir/jackett.tar.gz" "$url"; then
    echo_error "The Jackett download did not pass its sha256 check, see $log"
    exit 1
fi
if ! _as_user "$username" tar -xzf - -C "/home/$username" < "$jackett_dir/jackett.tar.gz" >> "$log" 2>&1; then
    echo_error "Could not extract Jackett into /home/$username (see $log)"
    exit 1
fi
echo_progress_done

echo_progress_start "Installing systemd service"
cat > /etc/systemd/system/jackett@.service << JAK
[Unit]
Description=jackett for %i
After=network.target

[Service]
SyslogIdentifier=jackett.%i
Type=simple
User=%i
NoNewPrivileges=yes
$(unit_hide_keys %i)
WorkingDirectory=/home/%i/Jackett
ExecStart=/bin/sh -c "/home/%i/Jackett/jackett_launcher.sh"
Restart=always
RestartSec=5
TimeoutStopSec=20
[Install]
WantedBy=multi-user.target
JAK

if [[ ! -f /home/${username}/Jackett/jackett_launcher.sh ]]; then
    _as_user "$username" tee "/home/${username}/Jackett/jackett_launcher.sh" > /dev/null << 'JL'
#!/bin/bash
user=$(whoami)

/home/${user}/Jackett/jackett

while pgrep -u ${user} JackettUpdater > /dev/null ; do
     sleep 1
done

echo "Jackett update complete"
JL
    _as_user "$username" chmod +x "/home/${username}/Jackett/jackett_launcher.sh"
fi
echo_progress_done "Service file installed"

echo_progress_start "Configuring jackett"
_as_user "$username" mkdir -p "/home/${username}/.config/Jackett" || {
    echo_error "Could not create Jackett's config folder for ${username}"
    exit 1
}
_as_user "$username" tee "/home/${username}/.config/Jackett/ServerConfig.json" > /dev/null << JSC
{
  "Port": 9117,
  "AllowExternal": true,
  "APIKey": "",
  "AdminPassword": "",
  "InstanceId": "",
  "BlackholeDir": "",
  "UpdateDisabled": false,
  "UpdatePrerelease": false,
  "BasePathOverride": "",
  "OmdbApiKey": "",
  "OmdbApiUrl": "",
  "ProxyUrl": "",
  "ProxyType": 0,
  "ProxyPort": null,
  "ProxyUsername": "",
  "ProxyPassword": "",
  "ProxyIsAnonymous": true
}
JSC

#shellcheck source=sources/functions/jackett
. /etc/swizzin/sources/functions/jackett
# before its first start: until then anyone reaching its port could set the admin password
if ! jackett_set_password "$password"; then
    echo_error "Could not set Jackett's admin password (see $log)"
    exit 1
fi

echo_progress_done "Jackett configured"

if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Installing nginx config"
    bash /etc/swizzin/scripts/nginx/jackett.sh
    systemctl reload nginx >> "$log" 2>&1
    echo_progress_done "Nginx configured"
else
    echo_warn_open Jackett "http://<your server>:9117"
fi

systemctl enable -q --now "jackett@${username}" 2>&1 | tee -a "$log"
if ! wait_http http://127.0.0.1:9117/ 300; then
    echo_error "Jackett did not start (journalctl -u jackett@${username})"
    exit 1
fi

touch /install/.jackett.lock

echo_success "Jackett installed"
