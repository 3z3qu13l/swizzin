#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

user=$(_get_master_username)
# the install sets up no mount: the master's own remote named gdrive, which rclone@ mounts, tells it was done
if _as_user "$user" timeout 5 grep -qsx '\[gdrive\]' "/home/$user/.config/rclone/rclone.conf"; then
    check_enabled_service "rclone@$user" || BAD=true
else
    echo_log_only "rclone has no gdrive remote for $user, skipping"
fi

evaluate_bad "rclone"
