#!/usr/bin/env bash

if [[ ! -f /install/.calibre.lock ]]; then
    echo_error "Calibre Content server requires calibre. Please run \`box install calibre\` first."
    exit 1
fi

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils

if [ -z "$CALIBRE_LIBRARY_USER" ]; then
    if ! CALIBRE_LIBRARY_USER="$(swizdb get calibre/library_user)"; then
        CALIBRE_LIBRARY_USER=$(_get_master_username)
        swizdb set "calibre/library_user" "$CALIBRE_LIBRARY_USER"
    fi
else
    echo_info "Setting calibre/library_user = $CALIBRE_LIBRARY_USER"
    swizdb set "calibre/library_user" "$CALIBRE_LIBRARY_USER"
fi

if [ -z "$CALIBRE_LIBRARY_PATH" ]; then
    if ! CALIBRE_LIBRARY_PATH="$(swizdb get calibre/library_path)"; then
        CALIBRE_LIBRARY_PATH="/home/$CALIBRE_LIBRARY_USER/Calibre Library"
        swizdb set "calibre/library_path" "$CALIBRE_LIBRARY_PATH"
    fi
else
    echo_info "Setting calibre/library_path = $CALIBRE_LIBRARY_PATH"
    swizdb set "calibre/library_path" "$CALIBRE_LIBRARY_PATH"
fi

_systemd() {
    # its own login, the library user's: other local accounts reach its port without going through nginx
    #shellcheck source=sources/functions/calibrecs
    . /etc/swizzin/sources/functions/calibrecs
    if ! calibrecs_set_login "$CALIBRE_LIBRARY_USER" "$(_get_user_password "$CALIBRE_LIBRARY_USER")"; then
        echo_warn "The Calibre content server has no account yet (see $log), so it lets nobody in: add one with calibre-server --userdb $(calibrecs_userdb "$CALIBRE_LIBRARY_USER") --manage-users, as ${CALIBRE_LIBRARY_USER}"
    fi
    cat > /etc/systemd/system/calibrecs.service << CALICS
[Unit]
Description=calibre content server
After=network.target

[Service]
Type=simple
User=$CALIBRE_LIBRARY_USER
Group=$CALIBRE_LIBRARY_USER
ExecStart=/usr/bin/calibre-server --max-opds-items=30 --max-opds-ungrouped-items=100 --port 8089 --enable-auth --userdb=$(calibrecs_userdb "$CALIBRE_LIBRARY_USER") "${CALIBRE_LIBRARY_PATH:=CALIBRE_LIBRARY_PATH_GOES_HERE}"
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
        bash /etc/swizzin/scripts/nginx/calibrecs.sh
        systemctl reload nginx
        echo_progress_done "nginx configured"
    fi

    if [[ "$CALIBRE_LIBRARY_SKIP" = "true" ]]; then
        echo_info "Please modify /etc/systemd/system/calibrecs.service to point to your library accordingly later."
        return
    fi

}

if [[ -n $1 ]]; then
    exit 0
fi

_systemd
_nginx

echo_progress_start "Enabling Calibre Content Server"
systemctl enable --now -q calibrecs
echo_progress_done "Calibre CS enabled"

echo_success "Calibre content server installed"

touch /install/.calibrecs.lock
