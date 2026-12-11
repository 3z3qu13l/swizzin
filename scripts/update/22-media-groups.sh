#!/bin/bash
# Jellyfin's install opened the private key and the .pfx to the master's group: closed once Jellyfin is
# gone or reads the .pfx by ACL. setfacl, not chmod, which would close Jellyfin's ACL instead of the group
master=$(_get_master_username)
ssl=/home/$master/.ssl
if [[ -d $ssl && ! -L $ssl ]] && { [[ ! -f /install/.jellyfin.lock ]] || getfacl -cp "$ssl/$master-self-signed.pfx" 2> /dev/null | grep -q '^user:jellyfin:'; }; then
    out=$(cd / && runuser -u "$master" -- find "$ssl" -maxdepth 1 -type f \( -name '*-self-signed.key' -o -name '*-self-signed.pfx' \) -exec setfacl -P -m g::- {} + 2>&1) ||
        echo_warn "The private key in $ssl stays readable by the group $master: $out"
fi
