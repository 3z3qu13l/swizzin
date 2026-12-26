#!/bin/bash
# The installs until 2026-12-26 gave Nextcloud's code to root and made an empty assets folder: its administration page
# refused to update it for both

[[ -f /install/.nextcloud.lock && -d /srv/nextcloud ]] || exit 0

# an admin may have moved it to another disk, a link in its place
dir=$(realpath /srv/nextcloud)
# not a folder of Nextcloud's: only when empty, else it is the admin's
rmdir "$dir/assets" 2> /dev/null

# any file left: one of an earlier run that was cut, or of an occ command run as root
[[ -n $(find "$dir" -path "$dir/data" -prune -o -user root -print -quit) ]] || exit 0
# its account: www-data on an install before Nextcloud had one of its own
owner=$(stat -L -c %U:%G "$dir/config")
if [[ $owner == root:* ]]; then
    echo_warn "Nextcloud's config belongs to root: its files are left as they are, and it cannot update itself"
    exit 0
fi
# shellcheck disable=SC2154 # log is exported by globals.sh
if find "$dir" -path "$dir/data" -prune -o -user root -execdir chown -h "$owner" {} + >> "$log" 2>&1; then
    echo_info "Nextcloud can update itself again: Administration settings > Overview"
else
    echo_warn "Could not give all of Nextcloud's files to its account (see $log): it cannot update itself"
fi
