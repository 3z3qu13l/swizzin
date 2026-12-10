#!/usr/bin/env bash
#
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#
systemctl -q stop jellyfin.service
apt_remove jellyfin jellyfin-ffmpeg
if [[ $(dpkg-query -W -f='${db:Status-Status}' jellyfin 2> /dev/null) == installed ]]; then
    echo_error "jellyfin could not be removed, see $log"
    exit 1
fi
# before the purge: it may delete the account, and its entries would stay under its uid, for the next account to get it
_media_acl_drop jellyfin "/home/$(_get_master_username)/.ssl" >> "$log" 2>&1
_media_access_drop jellyfin >> "$log" 2>&1
#
# its library database, metadata and settings stay, with the account that owns them, unless the master asks;
# JELLYFIN_PURGE=yes answers without a question
if [[ $JELLYFIN_PURGE == yes ]] || { [[ -z $JELLYFIN_PURGE ]] && ask "Delete Jellyfin's library database, metadata and settings in /var/lib/jellyfin and /etc/jellyfin?" N; }; then
    apt_remove --purge jellyfin jellyfin-ffmpeg
    rm_if_exists /var/lib/jellyfin
    # system.xml there says the server was set up: with the database gone, a reinstall would refuse to start
    rm_if_exists /etc/jellyfin
fi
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
