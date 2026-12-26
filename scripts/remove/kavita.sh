#!/bin/bash
# Kavita remover

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

# where its data is when an upgrade was stopped halfway
release_recover /opt/kavita config || exit 1
# its data is in its release folder: kept, it stays there alone
remove_app kavita Kavita "database, covers and settings" /opt/kavita/config - /opt/kavita
# an upgrade before /opt/kavita.new whose old release could not be put back told the admin to take it, and its data, from here
for dir in /opt/kavita.swizzin.*; do
    if [[ -d $dir/old/config ]]; then
        echo_warn "The Kavita data an upgrade could not put back stays in ${dir}/old/config: delete ${dir} if you do not need it"
    else
        rm -rf "$dir"
    fi
done
