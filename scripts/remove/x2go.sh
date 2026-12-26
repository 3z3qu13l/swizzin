#!/bin/bash
#
# [Quick Box :: Remove x2go package]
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
apt_remove --purge 'x2goserver*'
# only the desktop and sound packages the install added: their dependencies go with box remove's autoremove
apt_remove_added x2go/packages "xfce4 and pulseaudio stay: this install did not record whether swizzin added them. If nothing else uses them: apt purge xfce4 pulseaudio, then apt autoremove"
rm /install/.x2go.lock
