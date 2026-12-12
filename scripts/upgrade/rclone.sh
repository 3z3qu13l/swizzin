#!/bin/bash
# rclone upgrader: rclone's own selfupdate (checks the release's signed checksums), then restarts the running mounts

if [[ ! -f /install/.rclone.lock ]]; then
    echo_error "rclone doesn't appear to be installed!"
    exit 1
fi

# box install rclone's answer, if still exported: rclone reads it as its --allow-other flag and fails on "yes"
unset RCLONE_ALLOW_OTHER
before=$(/usr/bin/rclone version 2> /dev/null | head -n 1)
echo_progress_start "Updating rclone"
if ! /usr/bin/rclone selfupdate >> "$log" 2>&1; then
    # selfupdate exists since rclone 1.55 (2021)
    echo_error "rclone selfupdate failed, see $log. An rclone older than 1.55 cannot update itself: run curl https://rclone.org/install.sh | bash once"
    exit 1
fi
echo_progress_done
after=$(/usr/bin/rclone version | head -n 1)
if [[ $after == "$before" ]]; then
    echo_info "rclone is already the latest release (${after#rclone })"
    exit 0
fi
# only the mounts that run: the new binary is used from their restart on
if ! systemctl try-restart 'rclone@*.service' >> "$log" 2>&1; then
    echo_error "rclone was upgraded to ${after#rclone }, but some mounts did not restart: systemctl --failed 'rclone@*'"
    exit 1
fi
echo_success "rclone upgraded to ${after#rclone }"
