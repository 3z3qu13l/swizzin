#!/bin/bash
# Installs made before December 2026 left NZBGet without a login behind nginx (any local account reached it on
# 127.0.0.1), or with its published default login without nginx: each user's NZBGet gets a random login, which nginx
# sends for them
[[ -f /install/.nzbget.lock ]] || exit 0
#shellcheck source=sources/functions/nzbget
. /etc/swizzin/sources/functions/nzbget
changed=()
for u in $(_get_user_list); do
    # read as the user: root would follow a link planted in their home
    (cd / && runuser -u "$u" -- grep -qsx 'ControlPassword=\(tegbzn6789\)\?' "/home/${u}/nzbget/nzbget.conf") || continue
    nzbget_new_login "$u" && changed+=("$u")
done
nginx_due=
[[ -f /install/.nginx.lock ]] && ! grep -qs 'nzbget_auth' /etc/nginx/apps/nzbget.conf && nginx_due=1
((${#changed[@]})) || [[ -n $nginx_due ]] || exit 0

echo_progress_start "Giving NZBGet a login of its own${changed[*]:+ (${changed[*]})}"
if [[ -f /install/.nginx.lock ]]; then
    # writes the login nginx sends for each user, and restarts the running instances
    bash /etc/swizzin/scripts/nginx/nzbget.sh
    if nginx -t >> "$log" 2>&1; then
        systemctl reload nginx >> "$log" 2>&1
    else
        echo_error "nginx refused its new NZBGet config, see $log"
        exit 1
    fi
else
    for u in "${changed[@]}"; do systemctl try-restart "nzbget@${u}" >> "$log" 2>&1; done
fi
echo_progress_done
echo_info "NZBGet's password is now random: ControlPassword in ~/nzbget/nzbget.conf. Enter the user's name and it in the NZBGet download client of Sonarr, Radarr, Prowlarr or nzbhydra"
exit 0
