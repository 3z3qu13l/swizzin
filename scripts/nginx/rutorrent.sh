#!/bin/bash
# ruTorrent installation and nginx configuration
# Author: liara
# Copyright (C) 2017 Swizzin
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.

if [[ ! -f /install/.nginx.lock ]]; then
    echo_error "nginx does not appear to be installed, ruTorrent requires a webserver to function. Please install nginx first before installing this package."
    exit 1
fi

#shellcheck source=sources/functions/php
. /etc/swizzin/sources/functions/php
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/rtorrent
. /etc/swizzin/sources/functions/rtorrent
#shellcheck source=sources/functions/rutorrent
. /etc/swizzin/sources/functions/rutorrent

if [[ ! -f /install/.rutorrent.lock ]]; then
    rutorrent_install
    # the PHP modules it installed. Later runs leave it alone: rutorrent_setup restarts it when ruTorrent's pool changes
    restart_php_fpm
fi
rutorrent_nginx_config || exit 1
rutorrent_nginx_referer
rutorrent_nginx_login
rutorrent_user_config

rutorrent_setup
# kept by box remove. Once rutorrent_setup chose ruTorrent's account, which alone reads the key of the links
if [[ -f $rutorrent_kept_share_conf ]]; then
    rutorrent_fm_share_install && echo_info "The share links made before ruTorrent was removed open again"
elif [[ -d /srv/rutorrent/plugins/filemanager-share ]]; then
    # box remove nginx, unable to move the settings away, left the plugin without its public link
    rutorrent_fm_share_link
fi
# ruTorrent as www-data (an account named rutorrent swizzin did not create) gets the sockets here
rtorrent_socket_acl_sync
if [[ -z $SWIZZIN_NGINX_BATCH ]]; then
    echo_progress_start "Reloading nginx"
    systemctl reload nginx >> "$log" 2>&1
    echo_progress_done
fi
touch /install/.rutorrent.lock
