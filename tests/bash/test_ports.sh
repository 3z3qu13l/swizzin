#!/bin/bash
# The ports swizzin gives: sources/functions/ports and Transmission's peer port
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

check "a kept port, still free" 9080 "$(port_again 9080 9080 9090 2>/dev/null)"
# shellcheck disable=SC2034 # read by port_again
ports_claimed=(9080)
check "not one of another user's instance of the same install, not started yet" 9081 "$(port_again 9080 9080 9081 2>/dev/null)"
unset ports_claimed

# who takes the connections to 127.0.0.1, from what ss prints
who() {
    local sockets=$1
    ss() { echo "$sockets"; }
    port_listener_uid 9200
}
check "root's, which shows no uid" 0 "$(who "LISTEN 0 1 0.0.0.0:9200 0.0.0.0:* ino:1 sk:1 cgroup:/x")"
check "127.0.0.1 before every address" 1001 "$(who "LISTEN 0 1 127.0.0.1:9200 0.0.0.0:* uid:1001 ino:1 sk:1
LISTEN 0 1 0.0.0.0:9200 0.0.0.0:* uid:1002 ino:2 sk:2")"
check "every address, IPv6 included" 1003 "$(who "LISTEN 0 1 *:9200 *:* uid:1003 ino:1 sk:1 v6only:0 <->")"
check "neither another address nor IPv6 only" "" "$(who "LISTEN 0 1 127.0.0.2:9200 0.0.0.0:* uid:1001 ino:1 sk:1
LISTEN 0 1 [::1]:9200 [::]:* uid:1002 ino:2 sk:2")"
check "nobody" "" "$(who "")"
# a program's name, with what ss prints of the next one after it
check "a name on two lines hides no uid, and adds no listener" "1001 7" "$(
    declare -a local_uid=() first_uid=() first_pid=()
    _ports_listeners < <(printf '%s\n' 'LISTEN 0 1 127.0.0.1:9200 0.0.0.0:* users:(("' '. . . *:9300 ",pid=7,fd=3)) uid:1001 ino:1 sk:1')
    echo "${local_uid[*]} ${first_pid[*]}"
)"

# whose process listens, before the master's password goes there: the one ss names, whatever name it gave itself
sleep 300 &
other=$!
systemctl() { echo /system.slice/ombi.service; }
: >/root/cgroup
mount --bind /root/cgroup "/proc/$$/cgroup"
echo "0::/system.slice/ombi.service" >/root/cgroup
# has_port <users of the socket>: whether Ombi has the port
has_port() {
    local users=$1
    ss() { echo "LISTEN 0 1 127.0.0.1:3000 0.0.0.0:* users:($users)"; }
    unit_has_port ombi 3000 && echo yes || echo no
}
check "the app has its port" yes "$(has_port "(\"Ombi\",pid=$$,fd=3)")"
check "another process has it" no "$(has_port "(\"x\",pid=$other,fd=3)")"
check "another process, named as the app's" no "$(has_port "(\"x\",pid=$$,fd=3\",pid=$other,fd=3)")"
umount "/proc/$$/cgroup"
kill "$other"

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
