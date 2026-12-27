#!/bin/bash
# sources/functions/apt, apt_purge_keeping: folders a package deletes stay
# shellcheck disable=SC2329 # the command it stands in for is called by the function tested

# shellcheck source=tests/bash/lib.sh
. /etc/swizzin/tests/bash/lib.sh

apt_rc=0
# as the package does: its folders go, and one comes back empty
apt_remove() {
    echo "$*" >/root/apt-args
    rm -rf /etc/one /var/lib/two
    mkdir /etc/one
    ((apt_rc == 0)) || exit "$apt_rc"
}
fresh() {
    rm -rf /etc/one* /var/lib/two*
    mkdir -p /etc/one /var/lib/two
    echo mine >/etc/one/conf
    echo data >/var/lib/two/db
}
state() { cat /etc/one/conf /var/lib/two/db 2>&1 | paste -sd ' '; }
purge() { (apt_purge_keeping /etc/one /var/lib/two /etc/none -- pkg-a pkg-b) >/dev/null 2>&1; }

fresh
check_rc "the packages go" 0 purge
check "purged" "--purge pkg-a pkg-b" "$(cat /root/apt-args)"
check "the folders stay" "mine data" "$(state)"
check "nothing left beside them" "" "$(ls -d /etc/*.swizzin-kept /var/lib/*.swizzin-kept 2>/dev/null)"
fresh
apt_rc=1
check_rc "apt refuses" 1 purge
check "the folders are back" "mine data" "$(state)"
fresh
rm -f /root/apt-args
mkdir /var/lib/two.swizzin-kept
check_rc "one left by a removal that was cut stops it" 1 purge
check "before apt" "mine data no" "$(state) $([[ -e /root/apt-args ]] && echo yes || echo no)"

fresh
cp() { return 1; }
check_rc "a copy that fails stops it" 1 purge
check "with the folders as they were" "mine data" "$(state)"
check "and no copy left" "" "$(ls -d /etc/*.swizzin-kept /var/lib/*.swizzin-kept 2>/dev/null)"

exit "$fails"
