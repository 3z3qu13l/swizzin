#!/usr/bin/env bash

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

readarray -t users < <(_get_user_list)
for user in "${users[@]}"; do
    # the install sets up no mount: the user's own remote named gdrive, which rclone@ mounts, tells it was done
    _as_user "$user" timeout 5 grep -qsx '\[gdrive\]' "/home/$user/.config/rclone/rclone.conf" || {
        echo_log_only "rclone has no gdrive remote for $user, skipping"
        continue
    }
    check_enabled_service "rclone@$user" || BAD=true
done

evaluate_bad "rclone"
