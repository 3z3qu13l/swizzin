#!/usr/bin/env bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/calibre
. /etc/swizzin/sources/functions/calibre

if [ ! -f /install/.calibre.lock ]; then
    echo_error "Calibre is not installed"
    exit 1
fi

case "$(_os_arch)" in
    amd64)
        if ! calibre_run_installer; then
            echo_error "failed to upgrade calibre"
            exit 1
        fi
        ;;
    *)
        apt_install --only-upgrade calibre
        ;;
esac
# the content server runs calibre's code: it would keep the old one until its next restart
systemctl try-restart calibrecs >> "$log" 2>&1
echo_success "Calibre upgraded"
