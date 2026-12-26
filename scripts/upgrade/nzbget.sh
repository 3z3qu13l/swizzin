#!/bin/bash
# NZBGet upgrader: the latest release, unpacked next to the running one
# no-rollback: nzbget_swap puts the last release back when the new one does not answer, as the master, who owns the folder

# shellcheck source=sources/functions/nzbget
. /etc/swizzin/sources/functions/nzbget

master=$(_get_master_username)
latest=$(github_latest_or_exit NZBGet nzbgetcom/nzbget) || exit 1
latest=${latest#v}
current=$(nzbget_version "$master" "/home/$master/nzbget")
# .nzbget.swizzin-old: left by an upgrade that was cut, installed again
if [[ -n $current && ! -d /home/$master/.nzbget.swizzin-old ]] && dpkg --compare-versions "$current" ge "$latest"; then
    echo_info "NZBGet ${current} is the latest version"
    exit 0
fi

rm_as_user "$master" "/home/$master/.nzbget.swizzin-new"
if ! nzbget_unpack "$master" "/home/$master/.nzbget.swizzin-new" || [[ -z $(nzbget_version "$master" "/home/$master/.nzbget.swizzin-new") ]]; then
    rm_as_user "$master" "/home/$master/.nzbget.swizzin-new"
    echo_error "The NZBGet installer failed (see $log), the current version stays"
    exit 1
fi
echo_progress_start "Upgrading NZBGet to ${latest}"
nzbget_swap "$master" "$latest"
echo_progress_done
echo_success "NZBGet upgraded to ${latest}"
