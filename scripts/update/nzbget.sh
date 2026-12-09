#!/bin/bash
# Installs made before December 2026 left NZBGet without a login behind nginx (any local account reached it on
# 127.0.0.1), or with its published default login without nginx: each user's NZBGet gets a random login, which nginx
# sends for them. Once per user (swizdb nzbget/<user>/login-migrated), so that a login the admin turns off later is
# left off
[[ -f /install/.nzbget.lock ]] || exit 0
#shellcheck source=sources/functions/nzbget
. /etc/swizzin/sources/functions/nzbget
# the unit stopped and reloaded NZBGet through its client (-Q/-O), which cannot log in with the random login
if grep -qs 'nzbget -Q' /etc/systemd/system/nzbget@.service; then
    _service
fi
changed=() trusted=()
for u in $(_get_user_list); do
    # not once only: the login is useless while NZBGet trusts 127.0.0.1, and swizzin never set that address
    nzbget_drop_local_trust "$u" && trusted+=("$u")
    swizdb get "nzbget/${u}/login-migrated" > /dev/null 2>&1 && continue
    _as_user "$u" test -f "/home/${u}/nzbget/nzbget.conf" || continue
    # read as the user: root would follow a link planted in their home
    if _as_user "$u" grep -qsx 'ControlPassword=\(tegbzn6789\)\?' "/home/${u}/nzbget/nzbget.conf"; then
        nzbget_new_login "$u" || continue
        changed+=("$u")
    fi
    swizdb set "nzbget/${u}/login-migrated" 1
done
nginx_due=
[[ -f /install/.nginx.lock ]] && ! grep -qs 'nzbget_auth' /etc/nginx/apps/nzbget.conf && nginx_due=1
if ((${#trusted[@]})) && ! ((${#changed[@]})) && [[ -z $nginx_due ]]; then
    echo_progress_start "Closing NZBGet to other local accounts (${trusted[*]})"
    for u in "${trusted[@]}"; do systemctl try-restart "nzbget@${u}" >> "$log" 2>&1; done
    echo_progress_done
fi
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
    for u in "${changed[@]}" "${trusted[@]}"; do systemctl try-restart "nzbget@${u}" >> "$log" 2>&1; done
fi
echo_progress_done
((${#changed[@]})) && echo_warn "NZBGet's password of ${changed[*]} is now random: ControlPassword in /home/<user>/nzbget/nzbget.conf. Enter the user's name and it in the NZBGet download client of Sonarr, Radarr, Prowlarr or nzbhydra, which lose their connection to NZBGet until then"
exit 0
