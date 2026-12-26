#!/bin/bash
#VSFTPd deyeeter by flying sausages for swizzin 2020

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/letsencrypt
. /etc/swizzin/sources/functions/letsencrypt
#shellcheck source=sources/functions/vsftpd
. /etc/swizzin/sources/functions/vsftpd

systemctl disable -q --now vsftpd >> "$log" 2>&1
apt_remove --purge vsftpd
rm -f /etc/vsftpd.conf /var/log/vsftpd.log
# its log gone, the jail would stop fail2ban starting
f2b_jail_remove "$vsftpd_f2b_jail"
le_posthook_drop "systemctl restart vsftpd"

rm /install/.vsftpd.lock
