#!/bin/bash

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

user=$(_get_master_username)
dir=/home/$user/nzbget
# its settings, queue and history stay unless the master asks; NZBGET_PURGE=yes answers without a question. The
# downloads stay either way
purge=
ask_purge nzbget "Delete NZBGet's settings, queue and history in ${dir}?" && purge=1

remove_unit "nzbget@$user"
rm_as_user "$user" "/home/$user/.nzbget.swizzin-new" "/home/$user/.nzbget.swizzin-old"
if [[ -z $purge ]]; then
    echo_info "NZBGet stays in ${dir}, its settings and downloads included: a new install uses them again"
# NZBGet keeps its downloads in ~/nzbget/downloads: removing the program must not take them with it.
# Only finished, unfinished and queued nzb files count, its log is written there too
elif [[ -n $(find "$dir/downloads/"{completed,intermediate,nzb} -type f -print -quit 2> /dev/null) ]]; then
    # as the user: a root rm given these paths would follow ~/nzbget if the user swapped it for a link meanwhile
    _as_user "$user" find "$dir" -mindepth 1 -maxdepth 1 ! -name downloads -exec rm -rf {} +
    echo_info "The NZBGet downloads of ${user} are kept in ${dir}/downloads"
else
    rm_as_user "$user" "$dir"
fi

nginx_app_remove nzbget /etc/nginx/apps/nzbget.conf /etc/nginx/conf.d/0-nzbget-auth.conf
rm -f /install/.nzbget.lock
