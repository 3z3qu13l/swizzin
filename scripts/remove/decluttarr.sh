#!/bin/bash
# Decluttarr remover; python3-venv stays, other apps may use it

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/decluttarr
. /etc/swizzin/sources/functions/decluttarr

user=$(_get_master_username)
datadir=$(_decluttarr_datadir)
remove_unit decluttarr
rm_if_exists "$decluttarr_dir"

# its config and logs stay unless the master asks; DECLUTTARR_PURGE=yes answers without a question
if [[ $DECLUTTARR_PURGE == yes ]] || { [[ -z $DECLUTTARR_PURGE ]] && ask "Delete Decluttarr's config and logs in ${datadir}?" N; }; then
    # as the master: root never deletes through a link planted in the home
    runuser -u "$user" -- rm -rf "$datadir"
else
    echo_info "Decluttarr's config stays in ${datadir}: a new install uses it again"
fi
rm_if_exists /install/.decluttarr.lock
