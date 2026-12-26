#!/bin/bash
# Notifiarr remover; NOTIFIARR_PURGE=yes deletes its settings without a question

#shellcheck source=sources/functions/notifiarr
. /etc/swizzin/sources/functions/notifiarr

conf=$(_notifiarr_conf)
remove_app notifiarr Notifiarr settings "${conf%/*}" "$(_get_master_username)" "${notifiarr_bin%/*}"
