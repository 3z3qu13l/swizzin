#!/bin/bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/servarr
. /etc/swizzin/sources/functions/servarr

user=$(servarr_owner lidarr)
# its music database and settings stay unless the master asks; LIDARR_PURGE=yes answers without a question
if [[ $LIDARR_PURGE == yes ]] || { [[ -z $LIDARR_PURGE ]] && ask "Delete Lidarr's database and settings in /home/${user}/.config/Lidarr?" N; }; then
    purge=1
fi

remove_unit lidarr

rm -rf /opt/Lidarr
[[ -n $purge ]] && rm_as_user "$user" "/home/${user}/.config/Lidarr"
rm -rf /install/.lidarr.lock

if [[ -f /install/.nginx.lock ]]; then
    rm -rf /etc/nginx/apps/lidarr.conf
    systemctl reload nginx
fi

swizdb clear "lidarr/owner"
