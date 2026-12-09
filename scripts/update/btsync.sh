#!/bin/bash
# Resilio Sync installs before 2026-12 had no web UI login: whoever opened it first took the instance.
# Also deletes the apt source and keyring an earlier `box remove btsync` left

if [[ ! -f /install/.btsync.lock ]]; then
    if [[ -f /etc/apt/sources.list.d/btsync.list ]] && ! dpkg -s resilio-sync > /dev/null 2>&1; then
        rm -f /etc/apt/sources.list.d/btsync.list /usr/share/keyrings/btsync-archive-keyring.gpg
    fi
    exit 0
fi
#shellcheck source=sources/functions/btsync
. /etc/swizzin/sources/functions/btsync

[[ -f $btsync_conf ]] || exit 0
# without a webui block the web UI is off: nothing to protect
jq -e '.webui == null or (.webui | has("login"))' "$btsync_conf" > /dev/null 2>&1
case $? in
    0) ;;
    1)
        echo_progress_start "Setting Resilio Sync's web UI login to the master's"
        master=$(_get_master_username)
        if btsync_set_login "$master" "$(_get_user_password "$master")"; then
            systemctl try-restart resilio-sync >> "$log" 2>&1
            echo_progress_done
            echo_info "Resilio Sync's web UI is now on https://<your server>:8888 (a self-signed certificate) and asks for the login of ${master}"
        else
            echo_warn "Could not set Resilio Sync's web UI login (see $log): set one in its Settings > Web UI"
        fi
        ;;
    *) echo_warn "${btsync_conf} cannot be read as JSON: check that Resilio Sync's web UI asks for a login" ;;
esac
