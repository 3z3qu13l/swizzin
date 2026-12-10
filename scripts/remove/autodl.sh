#!/bin/bash
# Remove autodl from swizzin
#
users=($(cut -d: -f1 < /etc/htpasswd))
rm -rf /srv/rutorrent/plugins/autodl-irssi
for u in "${users[@]}"; do
    systemctl disable --now -q irssi@${u}
    _as_user "$u" rm -rf "/home/${u}/.autodl" "/home/${u}/.irssi" 2>> "$log"
done
rm /etc/systemd/system/irssi@.service
systemctl daemon-reload
rm /install/.autodl.lock
