#!/bin/bash
# Librespeed uninstaller for swizzin
# Author: hwcltjn

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

function _removeLibreSpeed() {
    # .new and .old are left by an interrupted upgrade
    sudo rm -rf /srv/librespeed /srv/librespeed.new /srv/librespeed.old
    sudo rm /etc/nginx/apps/librespeed.conf
    sudo rm /install/.librespeed.lock
    nginx_reload
}

_removeLibreSpeed
