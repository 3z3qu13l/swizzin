#!/bin/bash
# autobrr remover
# ludviglundgren 2021 for Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
remove_peruser_app autobrr /usr/bin/autobrrctl
rm_release_docs
