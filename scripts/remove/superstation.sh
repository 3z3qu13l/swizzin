#!/bin/bash
# Superstation IPTV remover; ffmpeg stays, other apps use it

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/superstation
. /etc/swizzin/sources/functions/superstation

remove_unit superstation
rm_if_exists "$superstation_dir"
rm_if_exists "${superstation_dir}.new"
rm_if_exists "${superstation_dir}.old"
rm -f "$(_superstation_datadir)".*.bak.tar
rm_if_exists "$(_superstation_datadir)"
if [[ -f $superstation_nginx_conf ]]; then
    rm -f "$superstation_nginx_conf"
    nginx_reload
fi
rm_if_exists /install/.superstation.lock
