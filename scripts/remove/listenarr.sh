#!/bin/bash
# Listenarr remover; LISTENARR_PURGE=yes deletes its library, database and settings without a question

#shellcheck source=sources/functions/listenarr
. /etc/swizzin/sources/functions/listenarr

remove_app listenarr Listenarr "library, database and settings" "$(_listenarr_datadir)" "$(_get_master_username)" "$listenarr_dir"
