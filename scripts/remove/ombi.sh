#!/bin/bash

#shellcheck source=sources/functions/ombi
. /etc/swizzin/sources/functions/ombi

# OMBI_PURGE=yes answers without a question
remove_app ombi Ombi "users, requests and settings" /etc/Ombi - /opt/Ombi
rm -f "$ombi_override"
rmdir --ignore-fail-on-non-empty "${ombi_override%/*}" 2> /dev/null
systemctl daemon-reload
swizdb clear ombi/admin
# the account stays with the data, so a new install reuses its uid and can still read them
if [[ ! -d /etc/Ombi ]] && id -u ombi > /dev/null 2>&1; then
    # shellcheck disable=SC2154 # log is exported by globals.sh
    userdel ombi >> "$log" 2>&1 || echo_warn "Could not delete the ombi account (see $log)"
fi
