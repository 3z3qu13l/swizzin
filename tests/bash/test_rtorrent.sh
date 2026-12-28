#!/bin/bash
# sources/functions/rtorrent: the port ranges of new rTorrent instances never overlap, nor another user's
# shellcheck disable=SC2329 # the commands it stands in for are called by the functions tested

# shellcheck source=tests/bash/lib.sh
. /etc/swizzin/tests/bash/lib.sh
# shellcheck source=sources/functions/rtorrent
. /etc/swizzin/sources/functions/rtorrent

asked=$(mktemp)
# all is taken by a listener but the last five blocks, from 65017, and user1 has the second
ss() {
    echo asked >>"$asked"
    seq 33000 65016 | sed 's/^/LISTEN 0 128 0.0.0.0:/'
}
_get_user_list() { printf '%s\n' master1 user1 user2; }
echo "network.port_range.set = 65118-65218" >/home/user1/.rtorrent.rc
chown user1: /home/user1/.rtorrent.rc

ranges=()
for name in master1 user2 user3 user4 user5; do
    rtorrent_port_range >/dev/null && ranges+=("$port-$portend")
done
check "each new instance gets a free block, once" "65017-65117 65219-65319 65320-65420 65421-65521" "$(printf '%s\n' "${ranges[@]}" | sort | paste -sd ' ')"
check_rc "and fails when none is left" 1 rtorrent_port_range
check "the ranges in use are read once" 1 "$(grep -c asked "$asked")"
rm -f "$asked" /home/user1/.rtorrent.rc

exit "$fails"
