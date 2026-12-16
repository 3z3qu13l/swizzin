#!/bin/bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
user=$(_get_master_username)
remove_unit nzbhydra

rm_if_exists /opt/nzbhydra2 /opt/nzbhydra2.new /opt/nzbhydra2.old
# its indexers, history and settings stay unless the master asks; NZBHYDRA_PURGE=yes answers without a question
if ask_purge nzbhydra "Delete NZBHydra's indexers, history and settings in /home/${user}/.config/nzbhydra2?"; then
    rm_as_user "$user" "/home/${user}/.config/nzbhydra2"
else
    echo_info "NZBHydra's data stays in /home/${user}/.config/nzbhydra2: a new install uses it again, with the master as its only login"
fi

rm -f /etc/nginx/apps/nzbhydra.conf
rm /install/.nzbhydra.lock
nginx_reload
