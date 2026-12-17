#!/bin/bash
#
# Quassel Installer
#
# Originally written for QuickBox.io. Ported to Swizzin
# Author: liara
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

IP=$(ip route get 1 | sed -n 's/^.*src \([0-9.]*\) .*$/\1/p')

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
# the package starts the core unconfigured on 0.0.0.0, where the first client to connect creates its admin
apt_install_masked quasselcore -- quassel-core

#shellcheck source=sources/functions/quassel
. /etc/swizzin/sources/functions/quassel
user=$(_get_master_username)
echo_progress_start "Setting up the quassel core"
# an unconfigured core lets the first client to connect create its admin
# shellcheck disable=SC2154 # log is exported by globals.sh
systemctl stop quasselcore >> "${log}" 2>&1
if ! quassel_setup "$user" "$(_get_user_password "$user")"; then
    systemctl disable -q quasselcore >> "${log}" 2>&1
    echo_error "Could not set up the quassel core (see ${log}), it stays stopped"
    exit 1
fi
echo_progress_done

echo_progress_start "Starting quassel"
systemctl enable -q --now quasselcore >> "${log}" 2>&1
echo_progress_done

echo_success "Quassel installed"
echo_info "Please install quassel-client on your personal computer and connect to the core at ${IP}:4242 as ${user}, with your password"

touch /install/.quassel.lock
