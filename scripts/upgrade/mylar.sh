#!/bin/bash
# Mylar upgrader for Swizzin
# Author: Brett
# Copyright (C) 2021 Swizzin

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/mylar
. /etc/swizzin/sources/functions/mylar
#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python

if [[ ! -f /install/.mylar.lock ]]; then
    echo_error "Mylar doesn't appear to be installed!"
    exit 1
fi

master=$(_get_master_username)
conf_dir=/home/${master}/.config/mylar
# the master's file: read as them, and only a version number goes into the name of the data's copies
current=$(_as_user "$master" head -c 32 /opt/mylar/.swizzin-version 2> /dev/null)
[[ $current =~ ^[0-9]+(\.[0-9]+)*$ ]] || current=
# a distribution upgrade changed the Python version, and box update could not repair the installed release: made again
if python3_venv_ok mylar && release_up_to_date Mylar MylarComics/mylar3 "$current" /opt/mylar; then exit 0; fi
port=$(mylar_port "$master") || {
    echo_error "Mylar's http_port in ${conf_dir}/config.ini is not a number, not upgrading"
    exit 1
}

# _mylar_answers: waits up to 5 minutes, a migration of its database included
function _mylar_answers() {
    wait_http --status '[1-4]??' "http://127.0.0.1:${port}/" 300
}

_mylar_latest
_download_latest
python3_release_swap Mylar mylar "$mylar_latest" "$current" _mylar_answers "$master" "$conf_dir" config.ini mylar.db
echo_success "Mylar upgraded to ${mylar_latest}"
