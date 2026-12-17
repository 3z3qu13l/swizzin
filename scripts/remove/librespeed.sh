#!/bin/bash
# Librespeed uninstaller for swizzin
# Author: hwcltjn

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

function _removeLibreSpeed() {
    # .new and .old are left by an interrupted upgrade
    rm -rf /srv/librespeed /srv/librespeed.new /srv/librespeed.old
    rm /etc/nginx/apps/librespeed.conf
    rm /install/.librespeed.lock
    nginx_reload
}

_removeLibreSpeed
