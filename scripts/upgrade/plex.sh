#!/bin/bash
# Upgrades Plex Media Server from the repo.plex.tv apt repository. The package stops Plex and starts it again if it was running

if [[ ! -f /install/.plex.lock ]]; then
    echo_error "Plex doesn't appear to be installed. What do you hope to accomplish by running this script?"
    exit 1
fi

apt_update
apt_install --only-upgrade plexmediaserver
echo_success "Plex upgraded"
