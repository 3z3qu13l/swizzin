#!/bin/bash
# Calibre installer

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/calibre
. /etc/swizzin/sources/functions/calibre

master=$(_get_master_username)

calibre_library_path "$master"

_install() {
    apt_install xdg-utils wget xz-utils libxcb-xinerama0 libfontconfig libgl1 libegl1 libopengl0 libxcb-cursor0 libxkbcommon0
    echo_progress_start "Installing calibre"
    if calibre_archive_runs; then
        if ! calibre_run_installer; then
            echo_error "failed to install calibre"
            exit 1
        fi
    else
        echo_info "calibre's own release does not run on this server (it needs amd64 and glibc ${calibre_glibc}): the older one of $(_os_codename) is installed instead"
        apt_install calibre
    fi
    echo_progress_done "Calibre installed"
}

_library() {
    if [ -e "$CALIBRE_LIBRARY_PATH" ]; then
        echo_info "Skipping library creation of $CALIBRE_LIBRARY_PATH"
        return 0
    fi

    if [ "$CALIBRE_LIBRARY_SKIP" = "true" ]; then
        # box test calibre then does not look for it
        swizdb set calibre/library_skip true
        echo_info "Library creation skipped."
        return 0
    fi

    echo_progress_start "Creating library"

    # Need to start a library with a book so might as well get some good ass literature here
    books=$(mktemp -d) || exit 1
    tmp_cleanup_add "$books"
    wget --timeout=30 --tries=3 https://www.gutenberg.org/ebooks/59112.epub.images -O "$books/rur.epub" >> "$log" 2>&1
    wget --timeout=30 --tries=3 https://www.gutenberg.org/ebooks/7849.epub.noimages -O "$books/trial.epub" >> "$log" 2>&1

    mkdir -p "$CALIBRE_LIBRARY_PATH"
    calibredb add "$books/rur.epub" "$books/trial.epub" --with-library "$CALIBRE_LIBRARY_PATH"/ >> "$log"
    chown -R "$master":"$master" "$CALIBRE_LIBRARY_PATH"
    chmod 0770 -R "$CALIBRE_LIBRARY_PATH"
    echo_progress_done "Library installed to $CALIBRE_LIBRARY_PATH"
}

_install
_library

echo_info "You can install calibreweb or calibrecs separately"
echo_docs "applications/calibreweb"

touch /install/.calibre.lock
echo_success "Calibre installed"
