#!/bin/bash

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

if ! user="$(swizdb get sonarr/owner)"; then
    user=$(grep User= /etc/systemd/system/sonarr.service | cut -d= -f2)
fi
# its series database and settings stay unless the master asks; SONARR_PURGE=yes answers without a question
if [[ $SONARR_PURGE == yes ]] || { [[ -z $SONARR_PURGE ]] && ask "Delete Sonarr's database and settings in /home/${user}/.config/Sonarr?" N; }; then purge=true; fi

remove_unit sonarr
rm -rf /opt/Sonarr
[[ $purge == true ]] && rm_as_user "$user" "/home/${user}/.config/Sonarr"

if [[ -f /install/.nginx.lock ]]; then
    rm -f /etc/nginx/apps/sonarr.conf
    systemctl reload nginx >> "$log" 2>&1
fi

swizdb clear sonarr/owner
rm /install/.sonarr.lock
