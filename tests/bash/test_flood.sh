#!/bin/bash
# box upgrade flood (sources/functions/flood): one user's broken Flood does not undo it for the others
# shellcheck disable=SC2329 # the commands it stands in for are called by the functions tested

# shellcheck source=tests/bash/lib.sh
. /etc/swizzin/tests/bash/lib.sh
# shellcheck source=sources/functions/flood
. /etc/swizzin/sources/functions/flood

# flood@<user>: runs when the file /root/on/<user> is there; answers unless "<user>" or "<user>:<release>" is in $broken
mkdir -p /root/on
systemctl() {
    local user=${*: -1}
    user=${user#flood@}
    case "$*" in
    *is-active*) [[ -f /root/on/$user ]] ;;
    start* | restart*)
        echo "$* $(cat "$flood_dir/.swizzin-version")" >>/root/started
        touch "/root/on/$user"
        ;;
    stop*) rm -f "/root/on/$user" ;;
    *) ;;
    esac
}
flood_port() { echo "$1"; }
wait_http() {
    local user=${1#http://127.0.0.1:}
    user=${user%/}
    [[ " $broken " != *" $user "* && " $broken " != *" $user:$(cat "$flood_dir/.swizzin-version") "* ]]
}
flood_build() {
    flood_version=2
    mkdir -p "$flood_dir.new"
    echo 2 >"$flood_dir.new/.swizzin-version"
}
# upgrade <broken>: from release 1 to 2, the three Floods running; prints the exit code and the release in place
upgrade() {
    broken=$1
    rm -rf "$flood_dir" "$flood_dir".* /root/started
    mkdir -p "$flood_dir"
    echo 1 >"$flood_dir/.swizzin-version"
    touch /root/on/{master1,user1,user2}
    (flood_download_latest) >/root/out 2>&1
    echo "$? $(cat "$flood_dir/.swizzin-version")"
}
for user in master1 user1 user2; do
    _as_user "$user" mkdir -p "/home/$user/.config/flood/db"
    echo "{}" | _as_user "$user" tee "/home/$user/.config/flood/db/users.db" >/dev/null
done

check "all of them answer" "0 2" "$(upgrade "")"
check "nobody is named" 0 "$(grep -c "does not answer" /root/out)"
check "one user's does not" "0 2" "$(upgrade user1)"
check "that user is named, no other" "for user1, while" "$(paste -sd ' ' /root/out | tr -s '\t ' ' ' | grep -oE "for user1.*while")"
check "the first one, the master's, does not" "0 2" "$(upgrade master1)"
check "the master is named" 1 "$(paste -sd ' ' /root/out | tr -s '\t ' ' ' | grep -c "for master1, while")"
check "none does with the new release: the former one is back" "1 1" "$(upgrade "master1:2 user1:2 user2:2")"
check "for everyone" "restart flood@user1 1 restart flood@user2 1 start flood@master1 1" "$(grep ' 1$' /root/started | sort | paste -sd ' ')"
check "one was broken before, the others by the release" "1 1" "$(upgrade "user1 master1:2 user2:2")"
check "that user is named once the former one is back" 1 "$(paste -sd ' ' /root/out | tr -s '\t ' ' ' | grep -c "for user1, while")"
# a folder its owner cannot write in, as with a full quota
rm -f /home/{master1,user1}/.config/flood/db/users.db.*.bak
chmod 555 /home/master1/.config/flood/db
check "the first one's accounts cannot be copied" "0 2" "$(upgrade "")"
check "another's are, for the way back" "no yes" \
    "$([[ -f /home/master1/.config/flood/db/users.db.1.bak ]] && echo yes || echo no) $([[ -f /home/user1/.config/flood/db/users.db.1.bak ]] && echo yes || echo no)"
check "and a broken release still goes back" "1 1" "$(upgrade "master1:2 user1:2 user2:2")"

exit "$fails"
