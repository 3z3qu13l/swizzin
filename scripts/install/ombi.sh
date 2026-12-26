#!/bin/bash
# Ombi installer
# Swizzin gplv3 and all that

#shellcheck source=sources/functions/ombi
. /etc/swizzin/sources/functions/ombi

function _dependencies() {
    echo_progress_start "Installing Ombi runtime dependencies"
    apt_install_icu
    echo_progress_done "Dependencies installed"
}

function _install() {
    ombi_download_latest

    # on 127.0.0.1 until the master is its admin
    ombi_listen 127.0.0.1
    systemctl enable --now -q ombi
}

_dependencies
# before its first start: an account found later, unless swizdb already says so, comes from an earlier install
[[ -f /etc/Ombi/Ombi.db ]] || swizdb set ombi/new yes
firststart_guard ombi 3000
_install
ombi_create_admin || install_no_login ombi Ombi ombi
firststart_drop ombi
systemctl daemon-reload
# once the master is its admin
if ! nginx_app_setup ombi Ombi; then
    ombi_listen 0.0.0.0
    echo_info "Ombi is accessible under port 3000"
fi
app_must_start Ombi ombi _ombi_answers
touch /install/.ombi.lock
echo_success "Ombi installed"
echo_info "Connect your media server and request apps in Ombi's settings"
