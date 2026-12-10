#!/bin/bash
#VSFTPd deyeeter by flying sausages for swizzin 2020

#shellcheck source=sources/functions/letsencrypt
. /etc/swizzin/sources/functions/letsencrypt

apt_remove vsftpd
rm /etc/vsftpd.conf
le_posthook_drop "systemctl restart vsftpd"

rm /install/.vsftpd.lock
