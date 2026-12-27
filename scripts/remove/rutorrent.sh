#!/bin/bash
# ruTorrent removal
# Author: liara

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/php
. /etc/swizzin/sources/functions/php
#shellcheck source=sources/functions/rtorrent
. /etc/swizzin/sources/functions/rtorrent
#shellcheck source=sources/functions/rutorrent
. /etc/swizzin/sources/functions/rutorrent
# a server box update did not finish: rm would empty the profiles through their mount
rutorrent_shared_drop || {
    echo_error "ruTorrent was not removed"
    exit 1
}
# the users' settings and share links stay unless the master asks; RUTORRENT_PURGE=yes answers without a question
if ! rutorrent_keep_profiles; then
    echo_error "Could not move the users' ruTorrent settings to ${rutorrent_kept} (full disk? see $log), ruTorrent was not removed: box update sets it up again, RUTORRENT_PURGE=yes deletes them"
    exit 1
fi
# shellcheck disable=SC2119 # its argument is optional, not needed here
rutorrent_teardown
