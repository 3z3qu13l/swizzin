#!/bin/bash
# Makes the master Ombi's admin when it still has none, while Ombi runs; an Ombi that has one is only recorded in
# swizdb. Until then it stays behind the site password, or on 127.0.0.1 without nginx. The retry the install points to
# when it could not make the admin ("run box update to try again"), and the fix for older installs, open to the network
[[ -f /install/.ombi.lock ]] || exit 0
#shellcheck source=sources/functions/ombi
. /etc/swizzin/sources/functions/ombi
swizdb get ombi/admin > /dev/null 2>&1 && exit 0
systemctl -q is-active ombi && ombi_create_admin 15
ombi_publish
exit 0
