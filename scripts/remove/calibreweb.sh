#!/bin/bash

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/calibreweb
. /etc/swizzin/sources/functions/calibreweb
#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python

# stopped before anything is deleted, and before app.db is moved: it writes its settings back when it stops
remove_unit calibreweb

# its users, shelves and settings (app.db) stay unless the master asks; CALIBREWEB_PURGE=yes answers without a
# question. Moved out, root's, as its folder and account go
if ask_purge calibreweb "Delete calibre-web's users, shelves and settings (/opt/calibreweb/app.db)?"; then
    rm -f "$calibreweb_kept" "$calibreweb_kept_key"
else
    if [[ -f /opt/calibreweb/app.db && ! -L /opt/calibreweb/app.db ]] && mv /opt/calibreweb/app.db "$calibreweb_kept"; then
        rm -f "$calibreweb_kept_key"
        [[ ! -f /opt/calibreweb/.key || -L /opt/calibreweb/.key ]] || mv /opt/calibreweb/.key "$calibreweb_kept_key" ||
            echo_warn "Could not keep calibre-web's key: the mail server password in its settings must be typed again"
        for f in "$calibreweb_kept" "$calibreweb_kept_key"; do
            [[ ! -f $f ]] || { chown root:root "$f" && chmod 600 "$f"; }
        done
        echo_info "calibre-web's users, shelves and settings stay in ${calibreweb_kept}: a new install uses them again"
    fi
fi
# both are the calibreweb account's: their content goes as that account
python3_venv_remove calibreweb
rm_owned_dir /opt/calibreweb
rm -rf /opt/kepubify
rm -f /usr/local/bin/kepubify

if [[ -f /install/.nginx.lock ]]; then
    rm /etc/nginx/apps/calibreweb.conf
    systemctl reload nginx
fi

if library=$(swizdb get calibre/library_path) && library=$(readlink -f -- "$library") && [[ -d $library ]]; then
    # the books calibre-web added would stay owned by its uid, for the next account to get it. First, so
    # _media_acl_drop, run as the owner, reaches them too. The library's owner can change it while root walks it:
    # find never follows a link, and -execdir names each file from its own folder, never through a path it could swap
    find "$library" -user calibreweb -execdir chown -h "$(stat -c %U "$library")": {} + 2>> "$log"
    _media_acl_drop calibreweb "$library" >> "$log" 2>&1
fi
_media_access_drop calibreweb >> "$log" 2>&1
userdel calibreweb -f -r >> "$log" 2>&1

if [ ! -f /install/.calibrecs.lock ] && [ ! -f /install/.calibre.lock ]; then
    echo_log_only "Clearing calibre swizdb"
    swizdb clear calibre/library_path
fi

rm /install/.calibreweb.lock
