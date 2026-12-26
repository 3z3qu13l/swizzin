#!/bin/bash
# Organizr removal
# Author: flying_sausages for Swizzin 2020

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/organizr
. /etc/swizzin/sources/functions/organizr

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
organizr_f2b_remove

nginx_reload
#shellcheck source=sources/functions/php
. /etc/swizzin/sources/functions/php
php_app_pool_remove organizr
