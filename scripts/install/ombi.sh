#!/bin/bash
# Ombi installer
# Swizzin gplv3 and all that

#shellcheck source=sources/functions/ombi
. /etc/swizzin/sources/functions/ombi

function _sources() {
    echo_progress_start "Installing ombi apt sources"
    ombi_apt_source || exit 1
    echo_progress_done "Sources installed"
    apt_update
}

function _dependencies() {
    echo_progress_start "Installing Ombi runtime dependencies"
    apt_install_icu
    echo_progress_done "Dependencies installed"
}

function _install() {
    if ombi_from_github; then
        ombi_github_upgrade || exit 1
    else
        _sources
        ombi_index_link
        apt_install ombi
    fi

    # on 127.0.0.1 until the master is its admin
    ombi_listen 127.0.0.1
    systemctl enable --now -q ombi
}

_dependencies
_install
ombi_create_admin
ombi_publish
touch /install/.ombi.lock
echo_success "Ombi installed"
echo_info "Connect your media server and request apps in Ombi's settings"
