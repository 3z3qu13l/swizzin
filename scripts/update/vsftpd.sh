#!/usr/bin/env bash
if [[ -f /install/.vsftpd.lock ]]; then
    #shellcheck source=sources/functions/letsencrypt
    . /etc/swizzin/sources/functions/letsencrypt
    # it warns itself: a certificate it cannot install must not stop box update
    le_vsftpd_hook || true
fi
