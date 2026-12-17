#!/bin/bash
# vsftpd installer
# Author: liara
# Copyright (C) 2017 Swizzin
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.
#

# the package starts vsftpd on Debian's own config, plain FTP without TLS, until the one below is written. Never left
# masked, also when apt fails and stops this script
# shellcheck disable=SC2154 # log is exported by globals.sh
systemctl mask -q vsftpd.service >> "$log" 2>&1
trap 'systemctl unmask -q vsftpd.service >> "$log" 2>&1' EXIT
apt_install vsftpd ssl-cert

# TLS 1.2 at least: ssl_tlsv1=NO turns TLS 1.0 off. vsftpd 3.0.5 (Debian 13, Ubuntu) has TLS 1.1 off by default;
# 3.0.3 (Debian 12) has no option for TLS 1.1, and refuses to start on one it does not know (ssl_tlsv1_1)

echo_progress_start "Configuring vsftpd"
cat > /etc/vsftpd.conf << VSC
listen=NO
listen_ipv6=YES
anonymous_enable=NO
local_enable=YES
write_enable=YES
force_dot_files=YES
local_umask=022
dirmessage_enable=YES
use_localtime=YES
xferlog_enable=YES
connect_from_port_20=YES
utf8_filesystem=YES
# off: with TLS 1.3, some clients fail the data connection when vsftpd requires the control session to be reused
require_ssl_reuse=NO
rsa_cert_file=/etc/ssl/certs/ssl-cert-snakeoil.pem
rsa_private_key_file=/etc/ssl/private/ssl-cert-snakeoil.key
ssl_enable=YES
force_local_logins_ssl=YES
force_local_data_ssl=YES
ssl_sslv2=NO
ssl_sslv3=NO
ssl_tlsv1=NO
pam_service_name=vsftpd
secure_chroot_dir=/var/run/vsftpd/empty
# passive data connections on a fixed range a firewall can open: above the apps' ports (10001-32001), below Plex
# (32400) and rTorrent's blocks (33000 up)
pasv_min_port=32002
pasv_max_port=32101

#ascii_upload_enable=YES
#ascii_download_enable=YES
#ftpd_banner=Welcome to blah FTP service.

#############################################
#Uncomment these lines to enable FXP support#
#############################################
#pasv_promiscuous=YES
#port_promiscuous=YES

###################
#Set a custom port#
###################
#listen_port=
VSC

# Check for LE cert, and copy it if available.
# shellcheck source=sources/functions/letsencrypt
. /etc/swizzin/sources/functions/letsencrypt
le_vsftpd_hook

systemctl unmask -q vsftpd.service >> "$log" 2>&1
trap - EXIT
systemctl enable -q vsftpd >> "$log" 2>&1
systemctl restart vsftpd
echo_progress_done "Configured vsftpd"

# the master's FTP password is also their SSH one: wrong ones are banned as the site's are (nginx_f2b_jail_write),
# with fail2ban's own vsftpd filter on vsftpd's log
vsftpd_jail=/etc/fail2ban/jail.d/swizzin-vsftpd.conf
if [[ -d ${vsftpd_jail%/*} ]]; then
    # fail2ban does not start with a jail whose log is missing, and vsftpd writes it at the first connection only
    touch /var/log/vsftpd.log
    cat > "$vsftpd_jail" << JAIL
# Written by swizzin (box install vsftpd). Your changes go in swizzin-vsftpd.local, which overrides it
[vsftpd]
enabled = true
backend = auto
logpath = /var/log/vsftpd.log
port = ftp,ftp-data,ftps,ftps-data,32002:32101
maxretry = 5
findtime = 10m
bantime = 1h
ignoreself = true
JAIL
    if systemctl -q is-active fail2ban; then
        fail2ban-client reload >> "$log" 2>&1 || echo_warn "fail2ban did not reload its config, see $log"
    fi
else
    echo_warn "fail2ban is not installed: wrong FTP passwords are not banned"
fi

echo_success "Vsftpd installed"
touch /install/.vsftpd.lock
