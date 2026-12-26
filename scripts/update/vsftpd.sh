#!/usr/bin/env bash
if [[ -f /install/.vsftpd.lock ]]; then
    #shellcheck source=sources/functions/letsencrypt
    . /etc/swizzin/sources/functions/letsencrypt
    # it warns itself: a certificate it cannot install must not stop box update
    le_vsftpd_hook || true
    #shellcheck source=sources/functions/vsftpd
    . /etc/swizzin/sources/functions/vsftpd
    # servers installed before it counted IPv6 networks, or before a change of it
    vsftpd_jail_write
fi
