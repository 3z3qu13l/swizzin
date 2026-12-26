#!/usr/bin/env bash

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/calibre
. /etc/swizzin/sources/functions/calibre

master=$(_get_master_username)
remove_app calibrecs "the Calibre content server" "users" "/home/${master}/.config/calibrecs" "$master"
calibre_library_forget
