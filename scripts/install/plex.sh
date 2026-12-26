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

# PLEX_CLAIM answers without a question, empty to leave the server unclaimed
if [[ -n ${PLEX_CLAIM+set} ]]; then
    claim=$PLEX_CLAIM
else
    echo_info "Please visit https://www.plex.tv/claim, login, copy your plex claim token to your clipboard and paste it here. This will automatically claim your server! Otherwise, you can leave this blank and to tunnel to the port instead."
    echo_query "Insert your Plex claim token" "e.g. 'claim-...' or blank"
    read -r claim
fi

echo_progress_start "Installing plex keys and sources ... "
apt_key_install https://downloads.plex.tv/plex-keys/PlexSign.v2.key /usr/share/keyrings/plexmediaserver.v2.gpg || {
    echo_error "The Plex signing key could not be downloaded"
    exit 1
}
# Clean up old/legacy Plex source files before writing our managed entry.
rm -f /etc/apt/sources.list.d/plexmediaserver.list /etc/apt/sources.list.d/plexmediaserver.sources
# repo.plex.tv is the signed Plex APT endpoint; downloads.plex.tv/repo/deb may be unsigned.
echo "deb [signed-by=/usr/share/keyrings/plexmediaserver.v2.gpg] https://repo.plex.tv/deb public main" > /etc/apt/sources.list.d/plex.list
apt_pin_origin plex repo.plex.tv plexmediaserver
echo

apt_update
echo_progress_done "Sources and keys retrieved and installed"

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
claimed=no
if [[ -n $claim ]]; then
    claimPlex "$claim" && claimed=yes
fi
# a library kept by box remove is still claimed
[[ $claimed == no && -n $(getPref PlexOnlineToken 2> /dev/null) ]] && claimed=yes
# no crash reports to Plex (on by default). Plex writes its settings back when it stops: it is stopped first, and
# started again below
if ! plex_wait_prefs || ! systemctl stop plexmediaserver || ! setPref sendCrashReports 0; then
    echo_warn "Could not turn off Plex's crash reports: untick Send crash reports to Plex in its Settings > General (Show Advanced)"
fi

# enabled too: after a box remove that kept the library, the package would leave it disabled
# shellcheck disable=SC2154 # log is exported by globals.sh
systemctl -q enable plexmediaserver >> "$log" 2>&1
systemctl restart plexmediaserver >> "$log" 2>&1
# any answer: a kept library can be set to refuse plain HTTP
app_must_start Plex plexmediaserver wait_http http://127.0.0.1:32400/identity 300

touch /install/.plex.lock

echo_success "Plex installed"
echo_info "Plex reads none of your folders yet. For each library folder, run: box media-access plex <folder>"
# an unclaimed server lets in whoever reaches it, local accounts and the private network included, and they can claim it
if [[ $claimed == no ]]; then
    echo_warn "Plex is not claimed: any other account on this server, or a machine
on the same private network, can open it and claim it until you do.
Claim it now with your plex.tv account (https://www.plex.tv/claim),
through an SSH tunnel. On your computer, run:
ssh -L 32400:127.0.0.1:32400 $(_get_master_username)@<your server>
then open:
http://127.0.0.1:32400/web"
fi
