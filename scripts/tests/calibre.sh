#!/usr/bin/env bash
# Calibre tests: its command-line tools run, and the library calibrecs and calibreweb read has its database, unless the
# install skipped it (CALIBRE_LIBRARY_SKIP=true)

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

calibredb --version >> "$log" 2>&1 || {
    echo_warn "calibredb does not run"
    BAD=true
}

user=$(swizdb get calibre/library_user 2> /dev/null) || user=$(_get_master_username)
library=$(swizdb get calibre/library_path 2> /dev/null) || library="/home/$user/Calibre Library"
if [[ $(swizdb get calibre/library_skip 2> /dev/null) == true ]]; then
    :
elif ! _test_as "$user" -e "$library"; then
    echo_warn "$user has no Calibre library at $library: calibrecs and calibreweb need one (calibredb add <book> --with-library \"$library\", as $user)"
elif ! _test_as "$user" -f "$library/metadata.db"; then
    echo_warn "$user has no Calibre library at $library (no metadata.db)"
    BAD=true
fi

evaluate_bad "calibre"
