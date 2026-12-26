#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

# _rtorrent_answers <user>: true when the user's rTorrent answers on the socket ruTorrent and Flood drive it through
_rtorrent_answers() {
    _as_user "$1" timeout 30 python3 -I -c '
import socket, sys
body = b"<?xml version=\"1.0\"?><methodCall><methodName>system.client_version</methodName><params></params></methodCall>"
head = b"CONTENT_LENGTH\0%d\0SCGI\x001\0" % len(body)
rtorrent = socket.socket(socket.AF_UNIX)
rtorrent.connect(sys.argv[1])
rtorrent.sendall(b"%d:%s,%s" % (len(head), head, body))
answer = b""
while chunk := rtorrent.recv(4096):
    answer += chunk
sys.exit(b"<methodResponse>" not in answer)' "/run/$1/.rtorrent.sock" >> "$log" 2>&1
}

readarray -t users < <(_get_user_list)
for user in "${users[@]}"; do
    set_up_for rTorrent "$user" "/home/$user/.rtorrent.rc" || continue
    check_service "rtorrent@$user" || {
        BAD=true
        continue
    }
    echo_log_only "Checking that the rTorrent of $user answers"
    _retry_fresh _rtorrent_answers "$user" || {
        echo_warn "The rTorrent of $user runs but does not answer on /run/$user/.rtorrent.sock"
        BAD=true
    }
done

evaluate_bad "rtorrent"
