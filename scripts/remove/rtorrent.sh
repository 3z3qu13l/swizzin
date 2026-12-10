#!/bin/bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
users=($(cut -d: -f1 < /etc/htpasswd))

if [[ -f /install/.rutorrent.lock || -f /install/.flood.lock ]]; then
    if ! ask "This will remove ruTorrent&/Flood. Continue?" Y; then
        exit 0
    fi
fi
for u in "${users[@]}"; do
    systemctl disable -q rtorrent@${u}
    systemctl stop -q rtorrent@${u}
    rm_as_user "$u" "/home/${u}/.rtorrent.rc"
done

#shellcheck source=sources/functions/rtorrent
. /etc/swizzin/sources/functions/rtorrent
echo_progress_start "Removing old rTorrent binaries and libraries ... "
remove_rtorrent
remove_xmlrpc_c
echo_progress_done

for a in rutorrent flood; do
    if [[ -f /install/.$a.lock ]]; then
        /usr/local/bin/swizzin/remove/$a.sh
    fi
done
# the socket folder's entries (rtorrent_socket_acl), once ruTorrent no longer changes them
for u in "${users[@]}"; do
    sed -i "\|^a+ /run/${u} |d" "/etc/tmpfiles.d/${u}.conf" 2> /dev/null
done
rm /etc/systemd/system/rtorrent@.service
systemctl daemon-reload
rm /install/.rtorrent.lock
