#!/bin/bash

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

user=$(cut -d: -f1 < /root/.master.info)
remove_unit xmrig
su - ${user} -c "screen -X -S xmrig quit" > /dev/null 2>&1
_as_user "$user" rm -rf "/home/${user}/.xmrig" 2>> "$log"
rm -rf /usr/local/bin/xmrig
# its install reserved 256 MB of huge pages for the miner: given back now, and at boot
if grep -qx 'vm.nr_hugepages=128' /etc/sysctl.conf; then
    sed -i '/^vm.nr_hugepages=128$/d' /etc/sysctl.conf
    sysctl -qw vm.nr_hugepages=0
fi
rm -rf /install/.xmrig.lock
