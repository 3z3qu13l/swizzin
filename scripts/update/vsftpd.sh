#!/usr/bin/env bash
if [[ -f /install/.vsftpd.lock ]]; then
    #shellcheck source=sources/functions/letsencrypt
    . /etc/swizzin/sources/functions/letsencrypt
    # shellcheck disable=SC2119 # its argument is optional
    le_vsftpd_hook
    #shellcheck source=sources/functions/vsftpd
    . /etc/swizzin/sources/functions/vsftpd
    # servers installed before it counted IPv6 networks, or before a change of it
    vsftpd_jail_write
fi
