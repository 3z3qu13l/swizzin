#!/bin/bash
# Organizr's setup page stayed open to anyone when the install could not run it. The nginx conf keeps the site
# password in front until the setup is done, and drops it on the first box update after
[[ -f /install/.organizr.lock && -f /etc/nginx/apps/organizr.conf ]] || exit 0
#shellcheck source=sources/functions/organizr
. /etc/swizzin/sources/functions/organizr
if organizr_setup_done; then
    grep -q 'auth_basic_user_file\|deny all' /etc/nginx/apps/organizr.conf || exit 0
    echo_info "Organizr's setup is done: its site password is taken away"
else
    grep -q 'auth_basic_user_file' /etc/nginx/apps/organizr.conf && exit 0
    echo_warn "Organizr's setup is not done, so your site password is now in front of it: finish it on /organizr/, then run box update"
fi
bash /usr/local/bin/swizzin/nginx/organizr.sh >> "$log" 2>&1 && systemctl reload nginx
exit 0
