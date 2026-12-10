#! /bin/bash
# Webmin yeeter
# flying_sausages 2020 for swizzin

# its purge leaves the start link
systemctl disable -q --now webmin >> "$log" 2>&1
apt_remove --purge webmin
rm -rf /etc/webmin
rm -f /etc/apt/sources.list.d/webmin.list /etc/apt/sources.list.d/webmin.list.save /etc/apt/trusted.gpg.d/webmin*.gpg /usr/share/keyrings/webmin-archive-keyring.gpg

if [[ -f /install/.nginx.lock ]]; then
    rm /etc/nginx/apps/webmin.conf
    systemctl reload nginx
fi

rm /install/.webmin.lock
