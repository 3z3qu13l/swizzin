#!/bin/bash
# Organizr removal
# Author: flying_sausages for Swizzin 2020

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

rm -rf /srv/organizr
rm -rf /srv/organizr_db
# the API key, hash key and registration password the install generated
rm -f /root/.organizr
rm -rf /etc/nginx/apps/organizr.conf
rm -rf /install/.organizr.lock
rm -f /etc/fail2ban/filter.d/organizr-auth.conf /etc/fail2ban/jail.d/organizr-auth.conf
command -v fail2ban-client > /dev/null && fail2ban-client reload >> "$log" 2>&1

nginx_reload
