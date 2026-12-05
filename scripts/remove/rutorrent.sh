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
rm -f /install/.rutorrent.nosymfollow.failed /install/.rutorrent.nginx-deny.failed /install/.rutorrent.nginx-php.failed /install/.rutorrent.tag /install/.rutorrent.account.foreign /install/.rutorrent.nginx-media.failed /install/.rutorrent.share.key
rm -rf /etc/nginx/apps/rutorrent.conf
nginx_reload
rutorrent_remove_account
rm -rf /srv/rutorrent

# the download listing and each user's XMLRPC location: only ruTorrent's nginx script writes them
rm -f /etc/nginx/apps/rindex.conf /etc/nginx/apps/*.scgi.conf
rm -rf /install/.rutorrent.lock
nginx_reload
