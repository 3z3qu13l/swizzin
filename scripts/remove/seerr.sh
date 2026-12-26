#!/bin/bash
# Seerr remover; SEERR_PURGE=yes deletes its users, requests and settings without a question

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/seerr
. /etc/swizzin/sources/functions/seerr

# the timer first, it would start its service again
remove_units=(seerr-setup.timer seerr seerr-setup)
remove_app seerr Seerr "users, requests and settings" "$(_seerr_datadir)" "$(_get_master_username)" "$seerr_dir"
