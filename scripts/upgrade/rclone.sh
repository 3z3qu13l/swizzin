#!/bin/bash
# rclone upgrader: rclone's own selfupdate (checks the release's signed checksums), then restarts the running mounts
# no-rollback: one program, without data: the former one is put back below when a mount does not stay up with the new one

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

# box install rclone's answer, if still exported: rclone reads it as its --allow-other flag and fails on "yes"
unset RCLONE_ALLOW_OTHER
before=$(/usr/bin/rclone version 2> /dev/null | head -n 1)
keep=$(mktemp) || exit 1
tmp_cleanup_add "$keep"
# shellcheck disable=SC2154 # log is exported by globals.sh
if ! cp -p /usr/bin/rclone "$keep" 2>> "$log"; then
    echo_error "Could not copy rclone aside (full disk?), it is not upgraded"
    exit 1
fi
echo_progress_start "Updating rclone"
if ! /usr/bin/rclone selfupdate >> "$log" 2>&1; then
    echo_error "rclone selfupdate failed, see $log"
    exit 1
fi
echo_progress_done
after=$(/usr/bin/rclone version | head -n 1)
if [[ $after == "$before" ]]; then
    echo_info "rclone is already the latest release (${after#rclone })"
    exit 0
fi
# only the mounts that run: the new binary is used from their restart on
mapfile -t mounts < <(systemctl list-units --state=active --plain --no-legend 'rclone@*.service' | awk '{print $1}')
if ! restart_checked rclone "${mounts[@]}"; then
    if install -m 755 "$keep" /usr/bin/rclone; then
        systemctl reset-failed "${mounts[@]}" 2> /dev/null
        systemctl restart "${mounts[@]}" >> "$log" 2>&1
        echo_error "${before} is back, and its mounts started again"
    fi
    exit 1
fi
echo_success "rclone upgraded to ${after#rclone }"
