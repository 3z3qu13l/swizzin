#!/bin/bash

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

app_name="prowlarr"

user=$(_get_master_username)
app_configdir="/home/$user/.config/${app_name^}"
app_dir="/opt/${app_name^}"
app_lockname="$app_name"

# its indexers and settings stay unless the master asks; PROWLARR_PURGE=yes answers without a question
if [[ $PROWLARR_PURGE == yes ]] || { [[ -z $PROWLARR_PURGE ]] && ask "Delete Prowlarr's indexers and settings in ${app_configdir}?" N; }; then
    purgeapp="True"
else
    purgeapp="False"
fi

remove_unit "$app_name"
rm -rf "$app_dir"

if [[ "$purgeapp" = "True" ]]; then
    rm_as_user "$user" "$app_configdir"
fi

if [[ -f /install/.nginx.lock ]]; then
    rm "/etc/nginx/apps/$app_name.conf"
    systemctl reload nginx >> "$log" 2>&1
fi

rm "/install/.$app_lockname.lock"
