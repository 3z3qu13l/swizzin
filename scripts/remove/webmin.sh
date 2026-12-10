#! /bin/bash
# Webmin yeeter
# flying_sausages 2020 for swizzin

apt_remove --purge webmin
rm -rf /etc/webmin
rm -f /etc/apt/sources.list.d/webmin.list /etc/apt/sources.list.d/webmin.list.save /etc/apt/trusted.gpg.d/webmin*.gpg /usr/share/keyrings/webmin-archive-keyring.gpg

if [[ -f /install/.nginx.lock ]]; then
    rm /etc/nginx/apps/webmin.conf
    systemctl reload nginx
fi

rm /install/.webmin.lock
