#!/bin/bash
# The qui, autobrr, netronome and shinkro archives used to be extracted as root straight into /usr/bin, and Navidrome's
# into /opt/navidrome: tar kept the owner recorded in the archive, a UID that can be a user of this server, who could
# then replace a binary that root or the master runs.

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

declare -A app=([qui]=qui [autobrr]=autobrr [autobrrctl]=autobrr [netronome]=netronome [shinkro]=shinkro)
for bin in "${!app[@]}"; do
    f=/usr/bin/$bin
    [[ -f $f && ! -L $f ]] || continue
    owner=$(stat -c '%U (UID %u):%G' "$f")
    if [[ $(stat -c %u:%g "$f") != 0:0 ]]; then
        chown root:root "$f" && chmod 755 "$f"
        echo_warn "$f belonged to ${owner}, now root: run box upgrade ${app[$bin]} if that account is not trusted"
    fi
done
rm_release_docs

# Navidrome writes only in ~/.config/navidrome: /opt/navidrome holds its release files
f=/opt/navidrome/navidrome
if [[ -f /install/.navidrome.lock && -d /opt/navidrome && -f $f && ! -L $f ]] && [[ $(stat -c %u:%g "$f") != 0:0 ]]; then
    owner=$(stat -c '%U (UID %u):%G' "$f")
    chown -R root:root /opt/navidrome
    # the master owned it by design until now; any other account could have replaced it
    if [[ ${owner%% *} == "$(_get_master_username)" ]]; then
        echo_log_only "$f belonged to ${owner}, now root"
    else
        echo_warn "$f belonged to ${owner}, now root: run box upgrade navidrome if that account is not trusted"
    fi
fi
exit 0
