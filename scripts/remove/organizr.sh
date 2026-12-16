#!/bin/bash
# Organizr removal
# Author: flying_sausages for Swizzin 2020

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

# its users and settings cannot stay: under /srv, without organizr.conf's deny, nginx would serve its database to
# anyone. Kept, all of it, unless the master agrees; ORGANIZR_PURGE=yes answers without a question
if ! ask_purge organizr "Removing Organizr deletes its users, settings and database in /srv/organizr and /srv/organizr_db. Continue?"; then
    echo_info "Organizr kept, its users, settings and database included: back them up, then run box remove organizr again"
    exit 10
fi
rm -rf /srv/organizr
rm -rf /srv/organizr_db
# the API key, hash key and registration password the install generated
rm -f /root/.organizr
rm -rf /etc/nginx/apps/organizr.conf
rm -rf /install/.organizr.lock
rm -f /etc/fail2ban/filter.d/organizr-auth.conf /etc/fail2ban/jail.d/organizr-auth.conf
command -v fail2ban-client > /dev/null && fail2ban-client reload >> "$log" 2>&1

nginx_reload
