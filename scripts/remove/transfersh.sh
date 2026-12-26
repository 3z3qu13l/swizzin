#!/bin/bash
# transfer.sh remover

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

user=$(_get_master_username)
remove_app transfersh transfer.sh "shared files" "/home/${user}/transfersh" "$user" /opt/transfersh
rm -f /etc/transfersh.env
