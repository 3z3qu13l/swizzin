#!/bin/bash

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

mapfile -t users < <(_get_user_list)
# its settings, queue and history stay unless the master asks; NZBGET_PURGE=yes answers without a question. The
# downloads stay either way
purge=
ask_purge nzbget "Delete NZBGet's settings, queue and history in ~/nzbget?" && purge=1

for u in "${users[@]}"; do
    systemctl stop -q nzbget@"$u"
    systemctl disable -q nzbget@"$u"
    rm -f "/etc/nginx/conf.d/$u.nzbget.conf"
    if [[ -z $purge ]]; then
        [[ -d /home/$u/nzbget ]] && echo_info "NZBGet of $u stays in /home/$u/nzbget, its settings and downloads included: a new install uses them again"
        continue
    fi
    # NZBGet keeps its downloads in ~/nzbget/downloads: removing the program must not take them with it.
    # Only finished, unfinished and queued nzb files count, its log is written there too
    d=/home/$u/nzbget/downloads
    if [[ -n $(find "$d/completed" "$d/intermediate" "$d/nzb" -type f -print -quit 2> /dev/null) ]]; then
        # as the user: a root rm given these paths would follow ~/nzbget if the user swapped it for a link meanwhile
        (cd / && runuser -u "$u" -- find "/home/$u/nzbget" -mindepth 1 -maxdepth 1 ! -name downloads -exec rm -rf {} +)
        echo_info "The NZBGet downloads of $u are kept in /home/$u/nzbget/downloads"
    else
        rm_as_user "$u" "/home/$u/nzbget"
    fi
done

rm /etc/systemd/system/nzbget@.service
systemctl daemon-reload
rm -f /etc/nginx/apps/nzbget.conf /etc/nginx/conf.d/0-nzbget-auth.conf
nginx_reload
rm /install/.nzbget.lock
