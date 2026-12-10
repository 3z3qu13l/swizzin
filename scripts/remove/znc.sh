#!/bin/bash
#ZNC Removal

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/letsencrypt
. /etc/swizzin/sources/functions/letsencrypt

remove_unit znc
# the renewal hook would go on writing znc.pem as the deleted znc account, and fail at each renewal
le_posthook_drop " /home/znc/.znc/znc.pem"
sudo -u znc crontab -l | sed '/znc/d' | crontab -u znc -
apt_remove znc
# pinned to Debian backports by older installs
rm -f /etc/apt/preferences.d/znc
userdel -rf znc
groupdel -f znc
rm /install/.znc.lock
