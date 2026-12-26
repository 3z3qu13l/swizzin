#!/bin/bash
# Decluttarr remover; DECLUTTARR_PURGE=yes deletes its config and logs without a question. python3-venv stays, other apps
# may use it

#shellcheck source=sources/functions/decluttarr
. /etc/swizzin/sources/functions/decluttarr

remove_app decluttarr Decluttarr "config and logs" "$(_decluttarr_datadir)" "$(_get_master_username)" "$decluttarr_dir"
