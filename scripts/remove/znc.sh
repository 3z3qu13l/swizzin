#!/bin/bash
#ZNC Removal

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/letsencrypt
. /etc/swizzin/sources/functions/letsencrypt
#shellcheck source=sources/functions/znc
. /etc/swizzin/sources/functions/znc

remove_unit znc
znc_jail_remove
# the renewal hook would go on writing znc.pem as the deleted znc account, and fail at each renewal
le_posthook_drop " /home/znc/.znc/znc.pem"
apt_remove znc
# its users, networks, chat logs and certificate stay, with the account that owns them, unless the master asks;
# ZNC_PURGE=yes answers without a question
if ask_purge znc "Delete ZNC's users, networks, chat logs and certificate in /home/znc/.znc?"; then
    userdel -rf znc
else
    echo_info "ZNC's data stays in /home/znc/.znc, with the znc account: a new install uses it again"
fi
rm /install/.znc.lock
