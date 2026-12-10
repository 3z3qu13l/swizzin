#!/bin/bash
#ZNC Removal

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/letsencrypt
. /etc/swizzin/sources/functions/letsencrypt

remove_unit znc
# the renewal hook would go on writing znc.pem as the deleted znc account, and fail at each renewal
grep -ls '^Le_PostHook=' /root/.acme.sh/*/*.conf | while IFS= read -r conf; do
    [[ $(le_posthook "$conf") == *" /home/znc/.znc/znc.pem"* ]] || continue
    hook=$(le_posthook_without "$conf" " /home/znc/.znc/znc.pem") && le_set_posthook "$conf" "$hook"
done
sudo -u znc crontab -l | sed '/znc/d' | crontab -u znc -
apt_remove znc
# pinned to Debian backports by older installs
rm -f /etc/apt/preferences.d/znc
userdel -rf znc
groupdel -f znc
rm /install/.znc.lock
