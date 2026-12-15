#!/bin/bash

# before Calibre, which its content server runs: kept when that removal fails
if [[ -f /install/.calibrecs.lock ]]; then
    if ! bash /etc/swizzin/scripts/remove/calibrecs.sh || [[ -f /install/.calibrecs.lock ]]; then
        echo_error "calibrecs could not be removed, Calibre kept"
        exit 1
    fi
fi

# Some systems could be apt-installed, some will have script/built setup
if [[ -e /usr/bin/calibre-uninstall ]]; then
    # The uninstaller reads /dev/tty and asks whether to remove the e-book format icons: script gives it a terminal, fed "y"
    # shellcheck disable=SC2154 # log is exported by globals.sh
    printf 'y\n' | script -qec /usr/bin/calibre-uninstall /dev/null >> "$log" 2>&1
else
    apt_remove calibre
fi

if [[ -e /opt/calibre ]] || command -v calibredb > /dev/null; then
    echo_error "Calibre is still installed, see $log (without /usr/bin/calibre-uninstall, delete /opt/calibre and the /usr/bin/calibre* links by hand)"
    exit 1
fi

rm /install/.calibre.lock
swizdb clear calibre/library_skip

if [ ! -f /install/.calibreweb.lock ] && [ ! -f /install/.calibrecs.lock ]; then
    echo_log_only "Clearing calibre swizdb"
    swizdb clear calibre/library_path
fi
