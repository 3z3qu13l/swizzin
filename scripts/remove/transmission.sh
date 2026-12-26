#!/bin/bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/transmission
. /etc/swizzin/sources/functions/transmission

# the downloads in ~/transmission always stay
remove_instances transmission "Transmission torrents, resume files and stats" "a new install uses them again, with new settings" .config/transmission-daemon ||
    for u in $(_get_user_list); do
        _as_user "$u" rm -f "/home/${u}/.config/transmission-daemon/settings.json"
    done

transmission_ppa_remove
apt_remove --purge transmission-common transmission-cli transmission-daemon
# masked by an install that stopped during apt
systemctl unmask -q transmission-daemon.service >> "$log" 2>&1
if [[ -f /etc/apparmor.d/local/transmission-daemon ]]; then
    rm -f /etc/apparmor.d/local/transmission-daemon
    if grep -q '^transmission-daemon ' /sys/kernel/security/apparmor/profiles 2> /dev/null; then
        apparmor_parser -r /etc/apparmor.d/transmission >> "$log" 2>&1
    fi
fi
_download_listing_drop tmsindex transmission/downloads
nginx_app_remove transmission /etc/nginx/apps/transmission.conf /etc/nginx/conf.d/swizzin-*.transmission.conf

rm /install/.transmission.lock
