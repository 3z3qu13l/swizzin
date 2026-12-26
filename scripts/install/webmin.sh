#! /bin/bash
# shellcheck disable=SC2024
# Webmin installer
# flying_sausages for swizzin 2020

_install_webmin() {
    echo_progress_start "Installing Webmin repo"
    rm -f /etc/apt/sources.list.d/webmin.list /usr/share/keyrings/webmin-archive-keyring.gpg

    apt_key_install https://download.webmin.com/developers-key.asc /usr/share/keyrings/webmin-archive-keyring.gpg || {
        echo_error "The Webmin signing key could not be downloaded"
        exit 1
    }

    cat > /etc/apt/sources.list.d/webmin.list << EOF
deb [signed-by=/usr/share/keyrings/webmin-archive-keyring.gpg] https://download.webmin.com/download/newkey/repository stable contrib
EOF
    apt_pin_origin webmin download.webmin.com webmin
    echo_progress_done "Repo added"
    apt_update
    apt_install webmin
}

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
# the package starts it on every address: no other machine reaches it until nginx's settings are in
firststart_offline webmin
_install_webmin
# a run after an install that did not finish: apt finds the package installed and starts nothing
systemctl enable -q --now webmin
if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Configuring nginx"
    bash /etc/swizzin/scripts/nginx/webmin.sh || exit 1
    systemctl reload nginx
    echo_progress_done
else
    echo_warn_open Webmin "https://<your server>:10000"
    echo_warn "Any account with sudo logs in to it as root, outside of sshd's rules (AllowUsers, PermitRootLogin, keys only)"
fi
firststart_online webmin
app_must_start Webmin webmin wait_http https://127.0.0.1:10000/ 60 -k

echo_success "Webmin installed"
echo_info "Please use any account with sudo permissions to log in"

touch /install/.webmin.lock
