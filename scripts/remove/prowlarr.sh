#!/bin/bash
# Prowlarr removal; PROWLARR_PURGE=yes deletes its database and settings without a question

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/servarr
. /etc/swizzin/sources/functions/servarr

servarr_remove prowlarr
