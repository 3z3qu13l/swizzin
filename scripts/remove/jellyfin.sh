#!/usr/bin/env bash
#
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#
# disabled first: apt remove, unlike purge, leaves its start link
systemctl disable -q --now jellyfin.service >> "$log" 2>&1
# jellyfin-server's purge deletes the library and the jellyfin account: it is purged only on the answer below. The
# others (jellyfin, jellyfin-web, jellyfin-ffmpeg<N>) hold no data
apt_remove jellyfin-server
others=$(dpkg-query -W -f='${db:Status-Abbrev} ${Package}\n' 'jellyfin*' 2> /dev/null | awk '$1 ~ /^[hir]/ && $2 != "jellyfin-server" {print $2}')
# shellcheck disable=SC2086 # one word per package
[[ -n $others ]] && apt_remove --purge $others
if [[ $(dpkg-query -W -f='${db:Status-Status}' jellyfin-server 2> /dev/null) == installed ]]; then
    echo_error "jellyfin could not be removed, see $log"
    exit 1
fi
# before the purge: it may delete the account, and its entries would stay under its uid, for the next account to get it
_media_acl_drop jellyfin "/home/$(_get_master_username)/.ssl" >> "$log" 2>&1
_media_access_drop jellyfin >> "$log" 2>&1
#
# its library database, metadata and settings stay, with the account that owns them, unless the master asks;
# JELLYFIN_PURGE=yes answers without a question
if ask_purge jellyfin "Delete Jellyfin's library database, metadata and settings in /var/lib/jellyfin and /etc/jellyfin?"; then
    apt_remove --purge jellyfin-server
    rm_if_exists /var/lib/jellyfin
    # system.xml there says the server was set up: with the database gone, a reinstall would refuse to start
    rm_if_exists /etc/jellyfin
else
    echo_info "Jellyfin's library and settings stay in /var/lib/jellyfin and /etc/jellyfin: a new install uses them again"
fi
firststart_drop jellyfin
rm_if_exists /var/log/jellyfin
rm_if_exists /var/cache/jellyfin
rm_if_exists /usr/share/jellyfin/web
# without them apt keeps querying the Jellyfin repository on every update
rm_if_exists /etc/apt/sources.list.d/jellyfin.list
rm_if_exists /etc/apt/preferences.d/swizzin-jellyfin
rm_if_exists /usr/share/keyrings/jellyfin-archive-keyring.gpg
#
# Remove the nginx conf and reload nginx.
if [[ -f /install/.nginx.lock ]]; then
    rm_if_exists /etc/nginx/apps/jellyfin.conf
    systemctl -q reload nginx.service
fi
#
rm_if_exists /install/.jellyfin.lock
