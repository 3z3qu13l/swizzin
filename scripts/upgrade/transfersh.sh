#!/bin/bash
# transfer.sh upgrader

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/transfersh
. /etc/swizzin/sources/functions/transfersh

upgrade_release transfersh transfer.sh dutchcoders/transfer.sh "${transfersh_bin%/*}"
