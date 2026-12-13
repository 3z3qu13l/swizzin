#!/bin/bash
#ZNC Removal

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/letsencrypt
. /etc/swizzin/sources/functions/letsencrypt

remove_unit znc
# the renewal hook would go on writing znc.pem as the deleted znc account, and fail at each renewal
le_posthook_drop " /home/znc/.znc/znc.pem"
apt_remove znc
userdel -rf znc
rm /install/.znc.lock
