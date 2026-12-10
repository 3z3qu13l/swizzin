#!/bin/bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/servarr
. /etc/swizzin/sources/functions/servarr

user=$(servarr_owner radarr)
# its movies database and settings stay unless the master asks; RADARR_PURGE=yes answers without a question
if [[ $RADARR_PURGE == yes ]] || { [[ -z $RADARR_PURGE ]] && ask "Delete Radarr's database and settings in /home/${user}/.config/Radarr?" N; }; then
    purge=1
fi

remove_unit radarr
rm -rf /opt/Radarr
[[ -n $purge ]] && rm_as_user "$user" "/home/${user}/.config/Radarr"

if [[ -f /install/.nginx.lock ]]; then
    rm /etc/nginx/apps/radarr.conf
    systemctl reload nginx
fi

swizdb clear radarr/owner
rm /install/.radarr.lock
