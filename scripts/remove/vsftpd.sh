#!/bin/bash
#VSFTPd deyeeter by flying sausages for swizzin 2020

#shellcheck source=sources/functions/letsencrypt
. /etc/swizzin/sources/functions/letsencrypt

systemctl disable -q --now vsftpd >> "$log" 2>&1
apt_remove --purge vsftpd
rm -f /etc/vsftpd.conf /var/log/vsftpd.log
le_posthook_drop "systemctl restart vsftpd"

rm /install/.vsftpd.lock
