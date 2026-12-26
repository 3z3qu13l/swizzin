#!/bin/bash
# The ports swizzin gives: sources/functions/utils (port, port_again) and Transmission's peer port
# shellcheck disable=SC2329 # the commands it stands in for are called by the functions tested

# shellcheck source=tests/bash/lib.sh
. /etc/swizzin/tests/bash/lib.sh
# shellcheck source=sources/functions/transmission
. /etc/swizzin/sources/functions/transmission

used=" "
ss() {
    local p
    # a listing of every socket, or of one port
    if [[ $* == *sport* ]]; then
        p=${*: -1}
        [[ $used != *" ${p##*:} "* ]] || echo "LISTEN 0 1 127.0.0.1:${p##*:} *:*"
    else
        for p in $used; do echo "LISTEN 0 1 127.0.0.1:$p 0.0.0.0:*"; done
    fi
}

used=" 9091 9092 "
echo "server 127.0.0.1:9093;" >/etc/nginx/conf.d/swizzin-user2.transmission.conf
swizdb set ports/9094 other
check "the only free port of the range" 9095 "$(port 9091 9095)"
check "it is registered" test_ports "$(swizdb get ports/9095)"
check_rc "no free port left" 1 port 9091 9095

settings() {
    _as_user "$1" mkdir -p "/home/$1/.config/transmission-daemon"
    echo "{\"peer-port\": $2}" | _as_user "$1" tee "/home/$1/.config/transmission-daemon/settings.json" >/dev/null
}
used=" "
check "the first peer port" 51314 "$(transmission_peer_port)"
settings user1 51314
used=" 51315 "
check "past another user's and a used one" 51316 "$(transmission_peer_port)"
settings user1 65535
check "a user who took the last port changes nothing" 51314 "$(transmission_peer_port)"
# shellcheck disable=SC2016 # as text
settings user1 '"x[$(touch /root/owned)]"'
check "a value that is no port" 51314 "$(transmission_peer_port)"
check "ran nothing" "" "$(ls /root/owned 2>/dev/null)"

exit "$fails"
