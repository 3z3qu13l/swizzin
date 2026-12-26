#!/bin/bash
# Maintainerr remover; MAINTAINERR_PURGE=yes deletes its rules, collections and settings without a question

#shellcheck source=sources/functions/maintainerr
. /etc/swizzin/sources/functions/maintainerr

remove_app maintainerr Maintainerr "rules, collections and settings" "$(_maintainerr_datadir)" "$(_get_master_username)" "$maintainerr_dir"
rm -f "$maintainerr_tmpfiles"
rm_if_exists "${maintainerr_socket%/*}"
