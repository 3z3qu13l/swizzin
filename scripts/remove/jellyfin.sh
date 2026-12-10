#!/usr/bin/env bash
#
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#
systemctl -q stop jellyfin.service
_media_acl_drop jellyfin "/home/$(_get_master_username)/.ssl" >> "$log" 2>&1
_media_access_drop jellyfin >> "$log" 2>&1
#
apt_remove --purge jellyfin jellyfin-ffmpeg
#
rm_if_exists /var/lib/jellyfin
# system.xml there says the server was set up: with the database gone, a reinstall would refuse to start
rm_if_exists /etc/jellyfin
rm_if_exists /var/log/jellyfin
rm_if_exists /var/cache/jellyfin
rm_if_exists /usr/share/jellyfin/web
# without them apt keeps querying the Jellyfin repository on every update
rm_if_exists /etc/apt/sources.list.d/jellyfin.list
rm_if_exists /usr/share/keyrings/jellyfin-archive-keyring.gpg
#
# Remove the nginx conf and reload nginx.
if [[ -f /install/.nginx.lock ]]; then
    rm_if_exists /etc/nginx/apps/jellyfin.conf
    systemctl -q reload nginx.service
fi
#
rm_if_exists /install/.jellyfin.lock
#
exit
