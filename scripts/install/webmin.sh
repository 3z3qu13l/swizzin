#! /bin/bash
# shellcheck disable=SC2024
# Webmin installer
# flying_sausages for swizzin 2020

_install_webmin() {
    echo_progress_start "Installing Webmin repo"
    apt_repo_add webmin Webmin https://download.webmin.com/developers-key.asc /usr/share/keyrings/webmin-archive-keyring.gpg \
        /etc/apt/sources.list.d/webmin.list "https://download.webmin.com/download/newkey/repository stable contrib" webmin || exit 1
    echo_progress_done "Repo added"
    apt_install webmin
}

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
#shellcheck source=sources/functions/webmin
. /etc/swizzin/sources/functions/webmin
# the package starts it on every address: no other machine reaches it until nginx's settings are in
firststart_offline webmin
_install_webmin
# a run after an install that did not finish: apt finds the package installed and starts nothing
systemctl enable -q --now webmin
if ! nginx_app_setup webmin Webmin; then
    # settings kept by box remove, from behind nginx
    if webmin_own_port; then systemctl try-restart webmin; fi
    echo_warn_open Webmin "$(webmin_url "<your server>")"
    echo_warn "Any account with sudo logs in to it as root, outside of sshd's rules (AllowUsers, PermitRootLogin, keys only)"
fi
firststart_online webmin
app_must_start Webmin webmin wait_http "$(webmin_url)" 60 -k

echo_success "Webmin installed"
echo_info "Please use any account with sudo permissions to log in"

touch /install/.webmin.lock
