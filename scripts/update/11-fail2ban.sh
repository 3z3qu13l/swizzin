#!/bin/bash
# fail2ban's stock sshd jail, on every server, counts one address at a time: over IPv6, its sshd-net6 counts the /64
# (setup.sh and box update)

#shellcheck source=sources/functions/fail2ban
. /etc/swizzin/sources/functions/fail2ban
f2b_jails_write "$f2b_sshd_jail" "# Written by swizzin (setup.sh, box update), with the settings of the sshd jail. Your changes go in swizzin-sshd.local" sshd
