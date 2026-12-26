#!/bin/bash
# Sportarr remover; SPORTARR_PURGE=yes deletes its database and settings without a question

#shellcheck source=sources/functions/sportarr
. /etc/swizzin/sources/functions/sportarr

remove_app sportarr Sportarr "database and settings" "$(_sportarr_datadir)" "$(_get_master_username)" "$sportarr_dir"
