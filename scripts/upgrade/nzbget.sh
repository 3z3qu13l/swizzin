#!/bin/bash
# shellcheck source=sources/functions/users
. /etc/swizzin/sources/functions/users
# shellcheck source=sources/functions/nzbget
. /etc/swizzin/sources/functions/nzbget
# shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

if [[ -f /install/.nzbget.lock ]]; then
    master=$(_get_master_username)
    if dpkg --compare-versions "$(cd / && runuser -u "$master" -- /home/$master/nzbget/nzbget --version | cut -d: -f2 | tr -d ' ')" le 21.1; then
        echo_progress_start "Upgrading nzbget to latest."

        users=$(_get_user_list)
        tmp_exec

        _download

        for u in ${users}; do
            echo_progress_start "Upgrading nzbget for $u"
            if ! (cd / && runuser -u "$u" -- sh "$nzbget_installer" --destdir /home/$u/nzbget) >> $log 2>&1; then
                echo_warn "The nzbget installer failed for $u, see $log"
                continue
            fi
            systemctl try-restart nzbget@${u} >> $log 2>&1
            echo_progress_done "Nzbget upgraded for $u"
        done

        echo_progress_start "Cleaning up"
        rm -rf "$nzbget_dir"

        echo_progress_done
    fi
fi
