#!/bin/bash
# Flood Upgrade Script
# Author: liara

readarray -t users < <(_get_user_list)

echo_progress_start "Upgrading flood"
# shellcheck disable=SC2154 # log is exported by globals.sh
npm install -g flood >> "${log}" 2>&1 || {
    echo_error "Flood failed to upgrade, see ${log}"
    exit 1
}
echo_progress_done

for user in "${users[@]}"; do
    systemctl try-restart "flood@${user}"
done
if [[ ! -f /install/.nginx.lock ]]; then
    #shellcheck source=sources/functions/flood
    . /etc/swizzin/sources/functions/flood
    # opens Flood once every user has made their account
    # shellcheck disable=SC2119 # its arguments are optional, none needed here
    flood_listen_no_nginx
fi
echo_success "Flood upgraded"
