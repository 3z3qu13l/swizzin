#!/bin/bash
#shellcheck source=sources/functions/nzbhydra
. /etc/swizzin/sources/functions/nzbhydra

user=$(_get_master_username)
data=/home/${user}/.config/nzbhydra2
# NZBHYDRA_PURGE=yes answers without a question
remove_app nzbhydra NZBHydra "indexers, history and settings" "$data" "$user" /opt/nzbhydra2
[[ ! -d $data ]] || echo_info "That new install makes the master its only login"
