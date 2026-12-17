#!/bin/bash
# Kavita upgrader

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/kavita
. /etc/swizzin/sources/functions/kavita

if [[ ! -f /install/.kavita.lock ]]; then
    echo_error "Kavita doesn't appear to be installed!"
    exit 1
fi

up_to_date=
release_up_to_date Kavita Kareadita/Kavita "$(cat "$kavita_dir/.swizzin-version" 2> /dev/null)" && up_to_date=1
[[ -n $up_to_date ]] || kavita_download_latest
# an install that could not make the master its admin left Kavita closed: retried here, also when up to date
# shellcheck disable=SC2119 # its arguments are optional, none needed here
kavita_create_admin
[[ -n $up_to_date ]] || echo_success "Kavita upgraded"
