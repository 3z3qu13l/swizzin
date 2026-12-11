#!/bin/bash

# box upgrade plex used to install mrworf/plexupdate (abandoned): Plex now upgrades from its apt repository
if [[ -d /opt/plexupdate ]]; then
    echo_info "Removing plexupdate: Plex is no longer upgraded automatically, run box upgrade plex (or box upgrade --all). It installs Plex's public releases: a Plex Pass beta stays until a public release passes it"
    rm -f /etc/cron.daily/plexupdate /etc/plexupdate.conf /etc/plexupdate.cron.conf
    rm -rf /opt/plexupdate
fi
