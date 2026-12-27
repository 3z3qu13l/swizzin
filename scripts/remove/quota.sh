#!/bin/bash
#
# [Quick Box :: Remove quotas]
#
# LOCAL REPOS
# Local _ packages   :   /etc/QuickBox/packages
# Author             :   QuickBox.IO | liara
# URL                :   https://quickbox.io
#
# QuickBox Copyright (C) 2016
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.
#
#################################################################################
#shellcheck source=sources/functions/quota
. /etc/swizzin/sources/functions/quota

mnt=$(quota_mount)
quotaoff -u "$mnt" >> "$log" 2>&1
# the kernel keeps its quota file locked while quotas are on
if quota_on "$mnt"; then
    echo_warn "User quotas are still on for $mnt: ${mnt%/}/aquota.user is kept"
else
    rm -f "${mnt%/}/aquota.user"
fi
# shellcheck disable=SC2119 # its arguments are optional, none needed here
quota_fstab_strip

if [[ -f /srv/rutorrent/plugins/diskspace/action.php ]]; then
    #shellcheck source=sources/functions/rutorrent
    . /etc/swizzin/sources/functions/rutorrent
    # ruTorrent's own version, which the install replaced
    rutorrent_git checkout HEAD -- plugins/diskspace/action.php >> "$log" 2>&1 ||
        echo_warn "ruTorrent's diskspace plugin keeps swizzin's quota version (it shows the whole disk once quotas are off)"
fi

apt_remove --purge quota
# until 2026-12-27, for ruTorrent's disk indicator
rm -f /etc/sudoers.d/quota
rm /install/.quota.lock
