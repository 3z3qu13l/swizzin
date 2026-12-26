#!/bin/bash
# Swizzin :: Shellinabox uninstaller
# Author: liara
#
# Copyright (C) 2017 Swizzin
# Licensed under GNU General Public License v3.0 GPL-3
#################################################################################
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

systemctl stop -q shellinabox
systemctl disable -q shellinabox

apt_remove --purge shellinabox

remove_unit shellinabox
nginx_app_remove shellinabox /etc/nginx/apps/shell.conf
rm -f /install/.shellinabox.lock
