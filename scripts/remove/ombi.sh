#!/bin/bash

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

systemctl disable -q --now ombi
if [[ -f /install/.nginx.lock ]]; then
    rm -f /etc/nginx/apps/ombi.conf
    systemctl reload nginx
fi

rm -rf /opt/Ombi /opt/Ombi.old /opt/Ombi.new

# its users, requests and settings stay unless the master asks; OMBI_PURGE=yes answers without a question
if ask_purge ombi "Delete Ombi's users, requests and settings in /etc/Ombi?"; then
    rm -rf /etc/Ombi
    # kept with the data, so a new install reuses its uid and can still read them
    if id -u ombi > /dev/null 2>&1; then
        # shellcheck disable=SC2154 # log is exported by globals.sh
        userdel ombi >> "$log" 2>&1 || echo_warn "Could not delete the ombi account (see $log)"
    fi
else
    echo_info "Ombi's users, requests and settings stay in /etc/Ombi, with the ombi account: a new install uses them again"
fi

rm -f /usr/local/lib/systemd/system/ombi.service
rm -f /etc/systemd/system/ombi.service.d/override.conf
firststart_drop ombi
rmdir --ignore-fail-on-non-empty /etc/systemd/system/ombi.service.d 2> /dev/null
systemctl daemon-reload

swizdb clear ombi/admin
rm /install/.ombi.lock
