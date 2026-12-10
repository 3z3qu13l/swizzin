#!/usr/bin/env bash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

if [ ! -f /install/.calibre.lock ]; then
    echo_error "Calibre is not installed"
    exit 1
fi

if ! check_installed libopengl0; then apt_install libopengl0; fi

case "$(_os_arch)" in
    amd64)
        # a fixed /tmp file a local user made first is kept when wget cannot write it, and root would run it
        installer=$(mktemp) || exit 1
        tmp_cleanup_add "$installer"
        if ! wget https://download.calibre-ebook.com/linux-installer.sh -O "$installer" >> $log 2>&1 ||
            ! bash "$installer" install_dir=/opt >> $log 2>&1; then
            echo_error "failed to upgrade calibre"
            exit 1
        fi
        ;;
    *)
        # echo_info "No upgrader yet! Your installation is currently managed by apt. Please use that in the meantime"
        apt_install --only-upgrade calibre
        ;;
esac
echo_success "Calibre upgraded"
