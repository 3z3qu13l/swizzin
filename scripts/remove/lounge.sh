#!/bin/bash

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

remove_unit lounge

yarn --non-interactive global remove thelounge >> /dev/null 2>&1
yarn --non-interactive cache clean >> /dev/null 2>&1

# its accounts, networks and chat logs stay, with the account that owns them, unless the master asks; LOUNGE_PURGE=yes
# answers without a question
if ask_purge lounge "Delete The Lounge's accounts, networks and chat logs in /opt/lounge?"; then
    rm_owned_dir /opt/lounge
    deluser lounge >> /dev/null 2>&1
else
    echo_info "The Lounge's data stays in /opt/lounge: a new install uses its accounts and chat logs again, with a new config.js"
fi

rm -f /etc/nginx/apps/lounge.conf
nginx_reload

rm -f /install/.lounge.lock
