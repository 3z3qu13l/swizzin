#!/bin/bash
# swizdash installer
# https://github.com/3z3qu13l/swizzin-dashboard
#
# GNU General Public License v3.0 or later

if [[ ! -f /install/.nginx.lock ]]; then
    echo_error "nginx does not appear to be installed, swizdash requires a webserver to function. Please install nginx first before installing this package."
    exit 1
fi

#shellcheck source=sources/functions/swizdash
. /etc/swizzin/sources/functions/swizdash
#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx

# iproute2: ss, which the helper uses to check who listens on a port
apt_install jq curl sudo vnstat iproute2

if ! id swizdash > /dev/null 2>&1; then
    useradd --system --home-dir /var/lib/swizdash --no-create-home --shell /usr/sbin/nologin swizdash
fi
# a usage history kept by an older box remove, which deleted the account: its uid may be another account's now.
# Root's first, so no link planted in it is followed, then the account's, before the release swap copies it as swizdash
if [[ -d /var/lib/swizdash && $(stat -c %U /var/lib/swizdash) != swizdash ]]; then
    if ! root_own_tree /var/lib/swizdash || ! chmod 700 /var/lib/swizdash ||
        ! find /var/lib/swizdash -execdir chown -h swizdash:swizdash {} +; then
        echo_error "Could not give the kept /var/lib/swizdash to the swizdash account (see $log)"
        exit 1
    fi
fi
# box writes the install and removal logs here, the dashboard only reads them
mkdir -p /var/log/swizdash/jobs
chown root:swizdash /var/log/swizdash /var/log/swizdash/jobs
chmod 0750 /var/log/swizdash /var/log/swizdash/jobs

swizdash_download

echo_progress_start "Configuring swizdash"
swizdash_token
swizdash_systemd
echo_progress_done

echo_progress_start "Configuring nginx"
bash /etc/swizzin/scripts/nginx/swizdash.sh || exit 1
systemctl reload nginx
echo_progress_done
app_must_start swizdash swizdash _swizdash_answers

touch /install/.swizdash.lock
echo_success "swizdash installed"
echo_info "swizdash is available at https://<your server>:$(nginx_conf_port /etc/nginx/sites-enabled/swizdash), every user logs in with their own swizzin password, the master manages the server"
