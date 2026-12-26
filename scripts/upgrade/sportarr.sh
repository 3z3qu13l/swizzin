#!/bin/bash
# Sportarr upgrader: the latest stable release, its database migrates on the next start

#shellcheck source=sources/functions/sportarr
. /etc/swizzin/sources/functions/sportarr

upgrade_release sportarr Sportarr Sportarr/Sportarr "$sportarr_dir"
