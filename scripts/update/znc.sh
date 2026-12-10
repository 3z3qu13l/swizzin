#!/bin/bash

if [[ -f /install/.znc.lock ]]; then
    #shellcheck source=sources/functions/letsencrypt
    . /etc/swizzin/sources/functions/letsencrypt
    le_znc_hook
elif grep -qsx "Description=ZNC, an advanced IRC bouncer" /etc/systemd/system/znc.service &&
    grep -qsx "ExecStart=/usr/bin/znc -f" /etc/systemd/system/znc.service; then
    # left by box remove znc before it removed it
    #shellcheck source=sources/functions/utils
    . /etc/swizzin/sources/functions/utils
    remove_unit znc
fi

# left in the certificate's renewal hook by box remove znc before it took it out: it fails at each renewal
if [[ ! -f /install/.znc.lock ]] && grep -qs '/home/znc/\.znc/znc\.pem' /root/.acme.sh/*/*.conf; then
    #shellcheck source=sources/functions/letsencrypt
    . /etc/swizzin/sources/functions/letsencrypt
    le_posthook_drop " /home/znc/.znc/znc.pem"
fi
