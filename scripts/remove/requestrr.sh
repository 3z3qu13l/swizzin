#!/bin/bash
# Requestrr remover; REQUESTRR_PURGE=yes deletes its settings without a question

#shellcheck source=sources/functions/requestrr
. /etc/swizzin/sources/functions/requestrr

remove_app requestrr Requestrr settings "$(_requestrr_confdir)" "$(_get_master_username)" "$requestrr_dir"
