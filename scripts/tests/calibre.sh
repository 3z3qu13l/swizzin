#!/usr/bin/env bash
# Calibre tests: its command-line tools run, and the library calibrecs and calibreweb read has its database

#shellcheck source=sources/functions/tests
. /etc/swizzin/sources/functions/tests

calibredb --version >> "$log" 2>&1 || {
    echo_warn "calibredb does not run"
    BAD=true
}

user=$(swizdb get calibre/library_user 2> /dev/null) || user=$(_get_master_username)
library=$(swizdb get calibre/library_path 2> /dev/null) || library="/home/$user/Calibre Library"
_test_as "$user" -f "$library/metadata.db" || {
    echo_warn "$user has no Calibre library at $library (no metadata.db)"
    BAD=true
}

evaluate_bad "calibre"
