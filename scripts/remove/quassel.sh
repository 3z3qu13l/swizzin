#!/bin/bash
#
# [Quick Box :: Remove quassel package]
#
# LOCAL REPOS
# Local _ packages   :   /etc/QuickBox/packages
# Author             :   QuickBox.IO | liara
# URL                :   https://quickbox.io
#
# QuickBox Copyright (C) 2016
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.
#
#################################################################################

#shellcheck source=sources/functions/quassel
. /etc/swizzin/sources/functions/quassel

# the install enabled it: neither apt remove nor purge deletes that start link
systemctl disable -q --now quasselcore >> "$log" 2>&1
f2b_app_jail_remove quassel
# the accounts, networks and logs stay for a later install unless the master asks; QUASSEL_PURGE=yes answers without a question
if ask_purge quassel "Delete the Quassel core's accounts, networks and chat logs in ${quassel_dir}?"; then
    apt_remove --purge quassel-core
    rm -rf "$quassel_dir"
else
    apt_remove quassel-core
    echo_info "The Quassel core's accounts and chat logs stay in ${quassel_dir}: a new install uses them again"
fi
# masked by an install that stopped during apt
systemctl unmask -q quasselcore.service >> "$log" 2>&1
rm /install/.quassel.lock
