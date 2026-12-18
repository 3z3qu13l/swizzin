#! /bin/bash
# Webmin yeeter
# flying_sausages 2020 for swizzin
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

# its purge leaves the start link
# shellcheck disable=SC2154 # log is exported by globals.sh
systemctl disable -q --now webmin >> "$log" 2>&1
apt_remove --purge webmin
rm -rf /etc/webmin
firststart_drop webmin
rm -f /etc/apt/sources.list.d/webmin.list /etc/apt/preferences.d/swizzin-webmin /usr/share/keyrings/webmin-archive-keyring.gpg

if [[ -f /install/.nginx.lock ]]; then
    rm /etc/nginx/apps/webmin.conf
    systemctl reload nginx
fi

rm /install/.webmin.lock
