#!/bin/bash
# Kavita upgrader

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/kavita
. /etc/swizzin/sources/functions/kavita

upgrade_release kavita Kavita Kareadita/Kavita "$kavita_dir"
# an install that could not make the master its admin left Kavita closed: retried here, also when up to date
kavita_create_admin || true
