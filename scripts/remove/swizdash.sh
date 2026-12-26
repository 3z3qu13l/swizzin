#!/bin/bash
# swizdash removal

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

# stopping an install started from the dashboard would leave that app half installed
if systemctl list-units --plain --no-legend --state=activating,active 'swizdash-job-*' | grep -q .; then
    echo_error "swizdash is installing or removing an app, try again once it is done"
    exit 1
fi
remove_units=(swizdash.socket swizdash)
remove_app swizdash swizdash "charts and usage history" /var/lib/swizdash - /opt/swizdash
# also a site made before its port was recorded: nginx would refuse one that includes a missing token
rm -f /etc/nginx/sites-enabled/swizdash /etc/nginx/swizdash-token.conf
nginx_reload
rm -f /etc/sudoers.d/swizdash /usr/local/sbin/swizdash-helper /run/swizdash-helper.lock
rm -rf /etc/swizdash /var/log/swizdash
# its account stays with its history: the next system account created would get the freed uid, and the history with it
[[ -d /var/lib/swizdash ]] || userdel swizdash > /dev/null 2>&1
# the settings swizdash saved before removing apps: the admin's to keep or delete
if compgen -G '/var/backups/swizdash/*.tar.gz' > /dev/null; then
    echo_info "The app settings swizdash saved before removals stay in /var/backups/swizdash (root only): delete them when no longer needed"
fi
