#!/bin/bash

# the old endpoint stays until the new key is in place, so a failed download is tried again next update
if [[ -f /etc/apt/sources.list.d/plexmediaserver.list ]] && apt_key_install https://downloads.plex.tv/plex-keys/PlexSign.v2.key /usr/share/keyrings/plexmediaserver.v2.gpg; then
    echo_info "Updating plex apt repo endpoint"
    rm /etc/apt/sources.list.d/plexmediaserver.list
    # shellcheck source=sources/functions/utils
    . /etc/swizzin/sources/functions/utils
    rm_if_exists /usr/share/keyrings/plex-archive-keyring.gpg
    rm_if_exists /usr/share/keyrings/plexmediaserver.gpg
    echo "deb [signed-by=/usr/share/keyrings/plexmediaserver.v2.gpg] https://repo.plex.tv/deb/ public main" > /etc/apt/sources.list.d/plex.list
    apt_update
fi

# box upgrade plex used to install mrworf/plexupdate (abandoned): Plex now upgrades from its apt repository
if [[ -d /opt/plexupdate ]]; then
    echo_info "Removing plexupdate: Plex is no longer upgraded automatically, run box upgrade plex (or box upgrade --all). It installs Plex's public releases: a Plex Pass beta stays until a public release passes it"
    rm -f /etc/cron.daily/plexupdate /etc/plexupdate.conf /etc/plexupdate.cron.conf
    rm -rf /opt/plexupdate
fi
