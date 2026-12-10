#!/bin/bash
# /librespeed/ answered without the site password: anyone could use the server's bandwidth

[[ -f /install/.librespeed.lock && -f /install/.nginx.lock ]] || exit 0
grep -qs auth_basic /etc/nginx/apps/librespeed.conf && exit 0

echo_progress_start "Putting the site password in front of LibreSpeed"
# a failure here must not stop the updaters that come after
if bash /usr/local/bin/swizzin/nginx/librespeed.sh && nginx -t >> "$log" 2>&1; then
    systemctl reload nginx >> "$log" 2>&1
    echo_progress_done
else
    echo_progress_done "Not done, see $log"
fi
