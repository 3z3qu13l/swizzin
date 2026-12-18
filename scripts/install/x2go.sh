#!/bin/bash
#
# x2go installer
#
# Author: liara
#
# swizzin Copyright (C) 2019
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.
#
#################################################################################

echo_info "Please note that both xfce4 and x2go are VERY heavy packages to install and will take quite some time. If you're concerned whether the install is still running or not, please inspect the swizzin log through another session by running \`tail -f /root/logs/swizzin.log\`"

# for box remove: the desktop and sound packages the admin had before stay. Recorded once the install succeeded
added=()
for pkg in xfce4 pulseaudio; do
    check_installed "$pkg" || added+=("$pkg")
done

apt_install xfce4
#disable lightdm because it causes suspend issues on Ubuntu
# shellcheck disable=SC2154 # log is exported by globals.sh
systemctl disable --now lightdm >> "${log}" 2>&1

apt_install x2goserver x2goserver-xsession pulseaudio

swizdb set x2go/packages "${added[*]}"
touch /install/.x2go.lock
echo_success "x2go installed"
