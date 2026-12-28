#!/bin/bash
# ruTorrent installation wrapper

if [[ ! -f /install/.nginx.lock ]]; then
    echo_error "nginx does not appear to be installed, ruTorrent requires a webserver to function. Please install nginx first before installing this package."
    exit 1
fi

if [[ ! -f /install/.rtorrent.lock ]]; then
    echo_error "ruTorrent is a GUI for rTorrent, which doesn't appear to be installed. Exiting."
    exit 1
fi

# box adduser: the new user's conf, profile and PHP only
if [[ -n $1 ]]; then
    #shellcheck source=sources/functions/php
    . /etc/swizzin/sources/functions/php
    #shellcheck source=sources/functions/utils
    . /etc/swizzin/sources/functions/utils
    #shellcheck source=sources/functions/rutorrent
    . /etc/swizzin/sources/functions/rutorrent
    rutorrent_user_config && rutorrent_setup
    exit
fi

bash /etc/swizzin/scripts/nginx/rutorrent.sh || {
    echo_error "Something went wrong"
    exit 1
}
systemctl reload nginx

if [[ ! -f /install/.ffmpeg.lock ]]; then
    echo_progress_start "Installing ffmpeg for ruTorrent"
    #shellcheck source=sources/functions/ffmpeg
    . /etc/swizzin/sources/functions/ffmpeg
    ffmpeg_install
fi

echo_success "ruTorrent installed"
