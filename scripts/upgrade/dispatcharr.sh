#!/bin/bash
# Dispatcharr upgrader: the latest stable release, its database migrated after a dump

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/dispatcharr
. /etc/swizzin/sources/functions/dispatcharr

# no-rollback: dispatcharr_download_latest puts the previous release and a dump of its database back when the new one does not answer
dispatcharr_write_uwsgi_ini
dispatcharr_download_latest
# the master's playlist and guide links, on a server installed before swizzin set them
dispatcharr_xc_password "$(_get_master_username)" ||
    echo_warn "Could not set the Dispatcharr XC password (see $log): set one in its settings to use the get.php and xmltv.php links"
# a server installed before swizzin closed them
dispatcharr_close_m3u_epg || echo_warn "Could not close Dispatcharr's M3U and EPG links to local networks (see $log)"
echo_success "Dispatcharr upgraded"
