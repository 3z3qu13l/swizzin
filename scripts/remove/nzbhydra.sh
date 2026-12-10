#!/bin/bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
user=$(_get_master_username)
remove_unit nzbhydra

rm_if_exists /opt/nzbhydra2
_as_user "$user" rm -rf "/home/${user}/.config/nzbhydra2" 2>> "$log"

rm -f /etc/nginx/apps/nzbhydra.conf
rm /install/.nzbhydra.lock
nginx_reload
