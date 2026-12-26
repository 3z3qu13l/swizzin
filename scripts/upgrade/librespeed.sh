#!/bin/bash
# LibreSpeed upgrader: the latest release
# no-rollback: a page nginx and PHP serve, without a service or data. The former folder goes back when the new one cannot take its place

#shellcheck source=sources/functions/librespeed
. /etc/swizzin/sources/functions/librespeed

upgrade_release librespeed LibreSpeed librespeed/speedtest "$librespeed_dir"
