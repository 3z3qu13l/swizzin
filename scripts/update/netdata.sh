#!/bin/bash
# The nginx setup could not restrict netdata to 127.0.0.1 with recent or missing netdata.conf files: it answered the
# network, without a password, on port 19999. The nginx script now can.
# A reinstall after an earlier removal left netdata's auto-updater timer masked.

[[ -f /install/.netdata.lock ]] || exit 0

if [[ $(systemctl is-enabled netdata-updater.timer 2> /dev/null) == masked ]]; then
    echo_progress_start "Turning netdata's auto-updates back on"
    systemctl unmask -q netdata-updater.timer && systemctl enable -q --now netdata-updater.timer >> "$log" 2>&1
    echo_progress_done
fi

[[ -f /install/.nginx.lock ]] || exit 0
#shellcheck source=sources/functions/netdata
. /etc/swizzin/sources/functions/netdata
conf=$(netdata_conf) && [[ $(netdata_web_bind "$conf") == "127.0.0.1" ]] && exit 0

echo_progress_start "Restricting netdata to nginx (127.0.0.1)"
# a failure here must not stop the updaters that come after
if bash /usr/local/bin/swizzin/nginx/netdata.sh; then echo_progress_done; else echo_progress_done "Not done"; fi
