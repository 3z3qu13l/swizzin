#!/bin/bash
# ruTorrent removal
# Author: liara

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/php
. /etc/swizzin/sources/functions/php
#shellcheck source=sources/functions/rtorrent
. /etc/swizzin/sources/functions/rtorrent
#shellcheck source=sources/functions/rutorrent
. /etc/swizzin/sources/functions/rutorrent
rutorrent_profiles_unmount || {
    echo_error "/srv/rutorrent/share/users is still mounted, ruTorrent was not removed"
    exit 1
}
# the users' settings and share links stay unless the master asks; RUTORRENT_PURGE=yes answers without a question
if ! rutorrent_keep_profiles; then
    # as it was
    _rutorrent_profiles_nosymfollow
    echo_error "Could not move the users' ruTorrent settings to ${rutorrent_kept} (full disk? see $log), ruTorrent was not removed. RUTORRENT_PURGE=yes deletes them"
    exit 1
fi
rm -f /install/.rutorrent.nosymfollow.failed /install/.rutorrent.tag /install/.rutorrent.account.foreign
rm -rf /etc/nginx/apps/rutorrent.conf "$rutorrent_referer_map"
nginx_reload
rutorrent_remove_account
rtorrent_socket_acl_sync
rutorrent_geoip_remove
rm -rf /srv/rutorrent
# the public pages of its file manager's plugins
rm -f /srv/fancyindex/share.php /srv/fancyindex/stream.php

# the download listing: only ruTorrent's nginx script writes it
served=$(_served_rel /etc/nginx/apps/rindex.conf torrents/rtorrent)
rm -f /etc/nginx/apps/rindex.conf
for u in $(_get_user_list); do
    _www_acl_drop "$u" "$served" >> "$log" 2>&1
done
rm -rf /install/.rutorrent.lock
nginx_reload
