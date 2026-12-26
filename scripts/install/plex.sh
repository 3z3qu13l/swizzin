#!/bin/bash
#
# [ swizzin :: Install plexmediaserver package]
# Originally authored by: JMSolo for QuickBox
# Modifications to QuickBox package by: liara / PastaGringo
# Maintained and updated for swizzin by: liara
#
# QuickBox Copyright (C) 2017 QuickBox.io
# Modifications for/by swizzin copyright (C) 2019 swizzin.ltd
#
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.
#

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

echo_progress_start "Installing plex keys and sources ... "
# Clean up old/legacy Plex source files before writing our managed entry.
rm -f /etc/apt/sources.list.d/plexmediaserver.list /etc/apt/sources.list.d/plexmediaserver.sources
# repo.plex.tv is the signed Plex APT endpoint; downloads.plex.tv/repo/deb may be unsigned.
apt_repo_add plex Plex https://downloads.plex.tv/plex-keys/PlexSign.v2.key /usr/share/keyrings/plexmediaserver.v2.gpg \
    /etc/apt/sources.list.d/plex.list "https://repo.plex.tv/deb public main" plexmediaserver || exit 1
echo_progress_done "Sources and keys retrieved and installed"

# the package starts it: no other machine or local account reaches it until it is claimed
firststart_offline plexmediaserver 32400 32401
apt_install plexmediaserver

if [[ ! -d /var/lib/plexmediaserver ]]; then
    mkdir -p /var/lib/plexmediaserver
fi
perm=$(stat -c '%U' /var/lib/plexmediaserver/)
if [[ ! $perm == plex ]]; then
    # a library kept by box remove. Links in it are never followed, and -execdir names each file from its own folder: its
    # owner can change the tree while root walks it
    find /var/lib/plexmediaserver -execdir chown -h plex:plex {} +
fi

#shellcheck source=sources/functions/plex
. /etc/swizzin/sources/functions/plex
# a library kept by box remove is still claimed. Asked only now: the token is valid 4 minutes, less than some downloads
if plex_wait_prefs && plex_unclaimed; then
    # PLEX_CLAIM answers without a question, empty to leave the server unclaimed
    if [[ -n ${PLEX_CLAIM+set} ]]; then
        claim=$PLEX_CLAIM
    else
        echo_info "Please visit https://www.plex.tv/claim, login, copy your plex claim token to your clipboard and paste it here within 4 minutes. This will automatically claim your server! Otherwise, you can leave this blank and claim it later through an SSH tunnel."
        echo_query "Insert your Plex claim token" "e.g. 'claim-...' or blank"
        read -r claim
    fi
    claimPlex "$claim"
fi
# no crash reports to Plex (on by default). Plex writes its settings back when it stops: it is stopped first, and
# started again below
if ! plex_wait_prefs || ! systemctl stop plexmediaserver || ! setPref sendCrashReports 0; then
    echo_warn "Could not turn off Plex's crash reports: untick Send crash reports to Plex in its Settings > General (Show Advanced)"
fi

# enabled too: after a box remove that kept the library, the package would leave it disabled
# shellcheck disable=SC2154 # log is exported by globals.sh
systemctl -q enable plexmediaserver >> "$log" 2>&1
# unclaimed, this rule takes over from firststart_offline's
#shellcheck source=sources/functions/localguard
. /etc/swizzin/sources/functions/localguard
local_guard_update plex
firststart_online plexmediaserver
systemctl start plexmediaserver >> "$log" 2>&1
# any answer: a kept library can be set to refuse plain HTTP
app_must_start Plex plexmediaserver wait_http http://127.0.0.1:32400/identity 300

touch /install/.plex.lock

echo_success "Plex installed"
echo_info "Plex reads none of your folders yet. For each library folder, run: box media-access plex <folder>"
if plex_unclaimed; then plex_warn_unclaimed; fi
