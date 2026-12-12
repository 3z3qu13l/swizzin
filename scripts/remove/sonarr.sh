#!/bin/bash

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

user=$(_get_master_username)
# its series database and settings stay unless the master asks; SONARR_PURGE=yes answers without a question
if [[ $SONARR_PURGE == yes ]] || { [[ -z $SONARR_PURGE ]] && ask "Delete Sonarr's database and settings in /home/${user}/.config/Sonarr?" N; }; then purge=true; fi

remove_unit sonarr
rm -rf /opt/Sonarr
[[ $purge == true ]] && rm_as_user "$user" "/home/${user}/.config/Sonarr"

if [[ -f /install/.nginx.lock ]]; then
    rm -f /etc/nginx/apps/sonarr.conf
    systemctl reload nginx >> "$log" 2>&1
fi

rm /install/.sonarr.lock
