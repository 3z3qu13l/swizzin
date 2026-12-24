#!/bin/bash
# sources utils (rm_as_user) too
#shellcheck source=sources/functions/rtorrent
. /etc/swizzin/sources/functions/rtorrent
readarray -t users < <(_get_user_list)

if [[ -f /install/.rutorrent.lock || -f /install/.flood.lock ]]; then
    # RTORRENT_REMOVE_CONFIRM=yes or no answers without a question
    if ! { [[ $RTORRENT_REMOVE_CONFIRM == yes ]] || { [[ -z $RTORRENT_REMOVE_CONFIRM ]] && ask "This will remove ruTorrent&/Flood. Continue?" Y; }; }; then
        echo_info "rTorrent, ruTorrent and Flood kept"
        exit 10
    fi
fi
# before rTorrent: without it a ruTorrent or Flood left behind only shows errors
for a in rutorrent flood; do
    if [[ -f /install/.$a.lock ]]; then
        if ! bash "/usr/local/bin/swizzin/remove/$a.sh" || [[ -f /install/.$a.lock ]]; then
            echo_error "$a could not be removed, rTorrent kept"
            exit 1
        fi
    fi
done
for u in "${users[@]}"; do
    systemctl disable -q "rtorrent@${u}"
    systemctl stop -q "rtorrent@${u}"
    rm_as_user "$u" "/home/${u}/.rtorrent.rc"
done

echo_progress_start "Removing old rTorrent binaries and libraries ... "
remove_rtorrent
echo_progress_done

# the socket folder's entries (rtorrent_socket_acl), once ruTorrent no longer changes them
for u in "${users[@]}"; do
    sed -i "\|^a+ /run/${u} |d" "$(_user_tmpfiles "$u")" 2> /dev/null
done
rm -f /etc/systemd/system/rtorrent@.service /etc/systemd/system/rtorrent@.service.d/{swizzin-nnp,10-swizzin-keys}.conf
rmdir /etc/systemd/system/rtorrent@.service.d 2> /dev/null
systemctl daemon-reload
rm /install/.rtorrent.lock
