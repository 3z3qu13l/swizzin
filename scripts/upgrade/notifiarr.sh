#!/bin/bash
# Notifiarr upgrader

#shellcheck source=sources/functions/notifiarr
. /etc/swizzin/sources/functions/notifiarr

upgrade_release notifiarr Notifiarr Notifiarr/notifiarr "${notifiarr_bin%/*}"
