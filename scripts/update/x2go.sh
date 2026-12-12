#!/bin/bash
# x2goserver now comes from the distribution. Ubuntu installs before 2026-12-05 added ppa:x2go/stable; Debian
# installs added the x2go repository and its x2go-keyring package, whose keys apt trusts for every source
rm -f /etc/apt/sources.list.d/x2go-ubuntu-stable-*
grep -qs 'signed-by=/usr/share/keyrings/x2go-archive-keyring.gpg' /etc/apt/sources.list.d/x2go.list || exit 0
echo_info "Removing the x2go apt repository: x2goserver now comes from Debian"
# its trusted.gpg.d keys are conffiles: a package only removed keeps them
if [[ $(dpkg-query -W -f='${db:Status-Status}' x2go-keyring 2> /dev/null) =~ ^(installed|config-files|half-) ]]; then
    apt_remove --purge x2go-keyring
fi
# last: the list is what brings a failed purge back on the next box update
rm -f /usr/share/keyrings/x2go-archive-keyring.gpg /etc/apt/sources.list.d/x2go.list
