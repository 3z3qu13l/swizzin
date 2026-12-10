#!/bin/bash
# Remove autodl from swizzin
#
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
users=($(cut -d: -f1 < /etc/htpasswd))
rm -rf /srv/rutorrent/plugins/autodl-irssi
for u in "${users[@]}"; do
    systemctl disable --now -q irssi@${u}
    rm_as_user "$u" "/home/${u}/.autodl" "/home/${u}/.irssi"
done
rm /etc/systemd/system/irssi@.service
systemctl daemon-reload
rm /install/.autodl.lock
