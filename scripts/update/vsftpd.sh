#!/usr/bin/env bash
#shellcheck source=sources/functions/letsencrypt
. /etc/swizzin/sources/functions/letsencrypt
if [[ -f /install/.vsftpd.lock ]]; then
    le_vsftpd_hook
else
    # left by box remove vsftpd before it took it away
    le_posthook_drop "systemctl restart vsftpd"
fi
