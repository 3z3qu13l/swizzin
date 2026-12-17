#!/bin/bash
#VSFTPd deyeeter by flying sausages for swizzin 2020

#shellcheck source=sources/functions/letsencrypt
. /etc/swizzin/sources/functions/letsencrypt

systemctl disable -q --now vsftpd >> "$log" 2>&1
apt_remove --purge vsftpd
rm -f /etc/vsftpd.conf /var/log/vsftpd.log
# its log gone, the jail would stop fail2ban starting
if [[ -f /etc/fail2ban/jail.d/swizzin-vsftpd.conf ]]; then
    rm -f /etc/fail2ban/jail.d/swizzin-vsftpd.conf
    if systemctl -q is-active fail2ban; then
        fail2ban-client reload >> "$log" 2>&1 || echo_warn "fail2ban did not reload its config, see $log"
    fi
fi
le_posthook_drop "systemctl restart vsftpd"

rm /install/.vsftpd.lock
