#!/bin/bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
user=$(_get_master_username)
remove_unit nzbhydra

rm_if_exists /opt/nzbhydra2 /opt/nzbhydra2.new /opt/nzbhydra2.old
rm_as_user "$user" "/home/${user}/.config/nzbhydra2"

rm -f /etc/nginx/apps/nzbhydra.conf
rm /install/.nzbhydra.lock
nginx_reload
