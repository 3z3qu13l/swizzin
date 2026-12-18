#!/bin/bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/transmission
. /etc/swizzin/sources/functions/transmission

echo_log_only "Removing Transmission"
readarray -t users < <(_get_user_list)
# the users' torrents, resume files and stats stay unless the master asks; TRANSMISSION_PURGE=yes answers without a
# question. The downloads in ~/transmission always stay
purge=
if ask_purge transmission "Delete the users' Transmission torrents, resume files and stats in ~/.config/transmission-daemon?"; then
    purge=1
else
    echo_info "The users' Transmission torrents stay in ~/.config/transmission-daemon: a new install uses them again, with new settings"
fi
for u in "${users[@]}"; do
    echo_log_only "Shutting down transmission@$u"
    systemctl stop transmission@"$u" >> "$log" 2>&1
    systemctl disable transmission@"$u" >> "$log" 2>&1
    if [[ -n $purge ]]; then
        rm_as_user "$u" "/home/${u}/.config/transmission-daemon"
    else
        _as_user "$u" rm -f "/home/${u}/.config/transmission-daemon/settings.json"
    fi
done

_transmission_ppa_available && add-apt-repository --remove ppa:transmissionbt/ppa -y >> "$log" 2>&1
apt_remove --purge transmission-common transmission-cli transmission-daemon
# masked by an install that stopped during apt
systemctl unmask -q transmission-daemon.service >> "$log" 2>&1
echo_log_only "Removing service file and nginx configs"
rm /etc/systemd/system/transmission@.service
rm /etc/nginx/apps/transmission.conf >> "$log" 2>&1
served=$(_served_rel /etc/nginx/apps/tmsindex.conf transmission/downloads)
rm -f /etc/nginx/apps/tmsindex.conf
rm /etc/nginx/conf.d/swizzin-*.transmission.conf >> "$log" 2>&1
if [[ -f /etc/apparmor.d/local/transmission-daemon ]]; then
    rm -f /etc/apparmor.d/local/transmission-daemon
    if grep -q '^transmission-daemon ' /sys/kernel/security/apparmor/profiles 2> /dev/null; then
        apparmor_parser -r /etc/apparmor.d/transmission >> "$log" 2>&1
    fi
fi
nginx_reload
for u in "${users[@]}"; do
    _www_acl_drop "$u" "$served" >> "$log" 2>&1
done
systemctl daemon-reload

rm /install/.transmission.lock
