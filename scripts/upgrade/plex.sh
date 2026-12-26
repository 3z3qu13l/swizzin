#!/bin/bash
# Upgrades Plex Media Server from the repo.plex.tv apt repository. The package stops Plex and starts it again if it was running

if [[ ! -f /install/.plex.lock ]]; then
    echo_error "Plex doesn't appear to be installed. What do you hope to accomplish by running this script?"
    exit 1
fi

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
was_active=$(systemctl is-active plexmediaserver)
apt_update
apt_install --only-upgrade plexmediaserver
# its first start on a new version can migrate its database. Any answer: it can be set to refuse plain HTTP
if [[ $was_active == active ]] && ! wait_http http://127.0.0.1:32400/identity 300; then
    echo_error "Plex was upgraded but does not answer (journalctl -u plexmediaserver)"
    exit 1
fi
echo_success "Plex upgraded"
