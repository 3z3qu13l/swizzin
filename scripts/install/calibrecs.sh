#!/usr/bin/env bash

if [[ ! -f /install/.calibre.lock ]]; then
    echo_error "Calibre Content server requires calibre. Please run \`box install calibre\` first."
    exit 1
fi

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/calibre
. /etc/swizzin/sources/functions/calibre

master=$(_get_master_username)

calibre_library_path "$master"

_systemd() {
    # its own login, the master's: other local accounts reach its port without going through nginx
    #shellcheck source=sources/functions/calibrecs
    . /etc/swizzin/sources/functions/calibrecs
    if ! calibrecs_set_login "$master" "$(_get_user_password "$master")"; then
        echo_warn "The Calibre content server has no account yet (see $log), so it lets nobody in: add one with calibre-server --userdb $(calibrecs_userdb "$master") --manage-users, as ${master}"
    fi
    cat > /etc/systemd/system/calibrecs.service << CALICS
[Unit]
Description=calibre content server
After=network.target

[Service]
Type=simple
User=$master
Group=$master
NoNewPrivileges=yes
$(unit_hide_keys "$master")
ExecStart=/usr/bin/calibre-server --max-opds-items=30 --max-opds-ungrouped-items=100 --port 8089 --enable-auth --userdb=$(calibrecs_userdb "$master") "$CALIBRE_LIBRARY_PATH"
Restart=on-failure
RestartSec=10


[Install]
WantedBy=multi-user.target
    
CALICS
    echo_progress_done "Calibre content server installed"
    echo_info "The Calibre content server will run on port 8089, please make note of this in case you want to use it in automation"
}

_nginx() {
    if [[ -f /install/.nginx.lock ]]; then
        echo_progress_start "Configuring nginx"
        bash /etc/swizzin/scripts/nginx/calibrecs.sh || exit 1
        systemctl reload nginx
        echo_progress_done "nginx configured"
    fi
}

_systemd
_nginx

# without a library calibre-server exits at once, and systemd would start it again every 10 seconds
if _test_as "$master" -f "$CALIBRE_LIBRARY_PATH/metadata.db"; then
    echo_progress_start "Enabling Calibre Content Server"
    systemctl enable --now -q calibrecs
    # any answer: its login asks first
    if ! wait_http http://127.0.0.1:8089/ 300; then
        echo_error "The Calibre content server did not start (journalctl -u calibrecs)"
        exit 1
    fi
    echo_progress_done "Calibre CS enabled"
else
    echo_warn "There is no Calibre library in ${CALIBRE_LIBRARY_PATH} yet, so the content server is not started. Once it exists (calibredb add <book> --with-library \"${CALIBRE_LIBRARY_PATH}\", as ${master}), run: systemctl enable --now calibrecs"
fi

echo_success "Calibre content server installed"

touch /install/.calibrecs.lock
