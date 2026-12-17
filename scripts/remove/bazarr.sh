#!/bin/bash

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python

remove_unit bazarr

# its settings, database and history in /opt/bazarr/data stay unless the master asks; BAZARR_PURGE=yes answers without
# a question. The folder is the master's: the release files go as the master, data stays for the install to reuse
if ask_purge bazarr "Delete Bazarr's settings, database and history in /opt/bazarr/data?"; then
    rm_owned_dir /opt/bazarr
elif [[ -d /opt/bazarr ]]; then
    _as_user "$(stat -c %U /opt/bazarr)" find /opt/bazarr -mindepth 1 -maxdepth 1 ! -name data -exec rm -rf {} + 2>> "$log"
    echo_info "Bazarr's data stays in /opt/bazarr/data: a new install uses it again"
fi
python3_venv_remove bazarr

rm -rf /etc/nginx/apps/bazarr.conf
nginx_reload

rm -rf /install/.bazarr.lock
