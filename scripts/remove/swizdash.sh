#!/bin/bash
# swizdash removal

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

# stopping an install started from the dashboard would leave that app half installed
if systemctl list-units --plain --no-legend --state=activating,active 'swizdash-job-*' | grep -q .; then
    echo_error "swizdash is installing or removing an app, try again once it is done"
    exit 1
fi
systemctl disable -q --now swizdash swizdash.socket >> "$log" 2>&1
rm -f /etc/systemd/system/swizdash.service /etc/systemd/system/swizdash.socket
systemctl daemon-reload
rm -f /etc/nginx/sites-enabled/swizdash /etc/nginx/swizdash-token.conf
nginx_reload
swizdb clear swizdash/nginx-port
swizdb clear release-swap/swizdash.socket > /dev/null 2>&1
rm -f /etc/sudoers.d/swizdash /usr/local/sbin/swizdash-helper /run/swizdash-helper.lock
rm -rf /opt/swizdash /etc/swizdash /var/log/swizdash
# its history stays unless the master asks; SWIZDASH_PURGE=yes answers without a question. Its account stays with it:
# the next system account created would get the freed uid, and the history with it
keep_account=''
if ask_purge swizdash "Delete swizdash's usage history (its charts) in /var/lib/swizdash?"; then
    rm -rf /var/lib/swizdash
else
    keep_account=1
    echo_info "swizdash's usage history stays in /var/lib/swizdash, with its swizdash account: a new install uses both again"
fi
# swizdash only writes this file when ptrace_scope was 0: back to 0, then the system's
# own sysctl files apply again in case one of them sets it
if [[ -f /etc/sysctl.d/60-swizdash-ptrace.conf ]]; then
    rm -f /etc/sysctl.d/60-swizdash-ptrace.conf
    sysctl -q -w kernel.yama.ptrace_scope=0 > /dev/null 2>&1
    sysctl -q --system > /dev/null 2>&1
fi
[[ -n $keep_account ]] || userdel swizdash > /dev/null 2>&1
# the settings swizdash saved before removing apps: the admin's to keep or delete
if compgen -G '/var/backups/swizdash/*.tar.gz' > /dev/null; then
    echo_info "The app settings swizdash saved before removals stay in /var/backups/swizdash (root only): delete them when no longer needed"
fi

rm -f /install/.swizdash.lock
