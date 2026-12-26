#!/bin/bash
# Superstation IPTV remover; ffmpeg stays, other apps use it

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/superstation
. /etc/swizzin/sources/functions/superstation

user=$(_get_master_username)
datadir=$(_superstation_datadir)
remove_app superstation Superstation "profiles, lists and recordings" "$datadir" "$user" "$superstation_dir"
if [[ ! -d $datadir ]]; then
    rm_as_user "$user" "$datadir".*.bak.tar
    rm -f "$superstation_password_file"
fi
