#!/bin/bash
# shellcheck source=sources/functions/users
. /etc/swizzin/sources/functions/users
# shellcheck source=sources/functions/nzbget
. /etc/swizzin/sources/functions/nzbget
# shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

if [[ ! -f /install/.nzbget.lock ]]; then
    echo_error "NZBGet doesn't appear to be installed!"
    exit 1
fi
master=$(_get_master_username)
latest=$(github_latest_version nzbgetcom/nzbget) || {
    echo_error "Failed to query GitHub for the latest NZBGet version"
    exit 1
}
latest=${latest#v}
current=$(cd / && runuser -u "$master" -- /home/$master/nzbget/nzbget --version | cut -d: -f2 | tr -d ' ')
if [[ -n $current ]] && dpkg --compare-versions "$current" ge "$latest"; then
    echo_info "NZBGet ${current} is the latest version"
    exit 0
fi
echo_progress_start "Upgrading nzbget to ${latest}"

users=$(_get_user_list)
tmp_exec

_download

# the installer keeps an existing nzbget.conf
for u in ${users}; do
    echo_progress_start "Upgrading nzbget for $u"
    if ! (cd / && runuser -u "$u" -- sh "$nzbget_installer" --destdir /home/$u/nzbget) >> $log 2>&1; then
        echo_warn "The nzbget installer failed for $u, see $log"
        failed=1
        continue
    fi
    systemctl try-restart nzbget@${u} >> $log 2>&1
    echo_progress_done "Nzbget upgraded for $u"
done

echo_progress_start "Cleaning up"
rm -rf "$nzbget_dir"

echo_progress_done
[[ -n $failed ]] && exit 1
echo_success "NZBGet upgraded to ${latest}"
