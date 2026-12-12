#!/bin/bash
# Debian installs of x2go used to add the x2go apt repository and its x2go-keyring package, whose keys apt trusts
# for every source: x2goserver now comes from Debian, as on Ubuntu
[[ -f /etc/apt/sources.list.d/x2go.list ]] || exit 0
echo_info "Removing the x2go apt repository: x2goserver now comes from Debian"
rm -f /etc/apt/sources.list.d/x2go.list
if [[ $(dpkg-query -W -f='${db:Status-Status}' x2go-keyring 2> /dev/null) == installed ]]; then
    apt_remove --purge x2go-keyring
fi
rm -f /usr/share/keyrings/x2go-archive-keyring.gpg
apt_update
