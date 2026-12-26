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
    # as the master: root never writes in a home. Elsewhere, they may not be able to make the folder
    local made books=() dir id file
    if [[ $CALIBRE_LIBRARY_PATH == "/home/$master/"* ]]; then
        _as_user "$master" mkdir -p "$CALIBRE_LIBRARY_PATH"
    else
        mkdir -p "$CALIBRE_LIBRARY_PATH" && chown "$master:$master" "$CALIBRE_LIBRARY_PATH"
    fi >> "$log" 2>&1 && _as_user "$master" chmod 770 "$CALIBRE_LIBRARY_PATH" >> "$log" 2>&1 && made=1

    # Need to start a library with a book so might as well get some good ass literature here
    dir=$(_as_user "$master" mktemp -d) || exit 1
    tmp_cleanup_add "$dir"
    for id in 59112.epub.images 7849.epub.noimages; do
        file=$dir/${id%%.*}.epub
        if _as_user "$master" wget --timeout=30 --tries=3 "https://www.gutenberg.org/ebooks/$id" -O "$file" >> "$log" 2>&1; then
            books+=("$file")
        fi
    done
    [[ -z $made || ${#books[@]} == 0 ]] || _as_user "$master" env HOME="$dir" calibredb add "${books[@]}" --with-library "$CALIBRE_LIBRARY_PATH" >> "$log" 2>&1
    if ! _as_user "$master" test -f "$CALIBRE_LIBRARY_PATH/metadata.db"; then
        # left there, the next install would take it for a library
        [[ -z $made ]] || _as_user "$master" rmdir "$CALIBRE_LIBRARY_PATH" 2>> "$log"
        echo_warn "Could not create the library $CALIBRE_LIBRARY_PATH (see $log): calibrecs and calibreweb need one. Add a first book as $master: calibredb add <book> --with-library \"$CALIBRE_LIBRARY_PATH\""
        return 0
    fi
    echo_progress_done "Library installed to $CALIBRE_LIBRARY_PATH"
}

_install
_library

echo_info "You can install calibreweb or calibrecs separately"
echo_docs "applications/calibreweb"

touch /install/.calibre.lock
echo_success "Calibre installed"
