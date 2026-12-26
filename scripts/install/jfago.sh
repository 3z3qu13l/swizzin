#!/usr/bin/env bash
#
# authors: SavageCore
#
# Licensed under GNU General Public License v3.0 GPL-3 (in short)

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/jfago
. /etc/swizzin/sources/functions/jfago
#shellcheck source=sources/functions/localguard
. /etc/swizzin/sources/functions/localguard

# Add the jfa-go official repository and key to our installation so we can use apt-get to install it.
echo_progress_start "Setting up jfa-go repository"
apt_key_install https://apt.hrfee.dev/hrfee.pubkey.gpg /usr/share/keyrings/jfa-go-archive-keyring.gpg || {
    echo_error "The jfa-go signing key could not be downloaded"
    exit 1
}
echo "deb [signed-by=/usr/share/keyrings/jfa-go-archive-keyring.gpg arch=$(dpkg --print-architecture)] https://apt.hrfee.dev trusty main" > /etc/apt/sources.list.d/jfa-go.list
apt_pin_origin jfago apt.hrfee.dev jfa-go
echo_progress_done "Repository added"

# Install jfa-go using apt functions.
# Install crudini to edit the config file (nginx/jfago.sh)
apt_update
apt_install jfa-go crudini

# Create jfago user
useradd -r jfago -s /usr/sbin/nologin > /dev/null 2>&1

# Create systemd service
echo_progress_start "Setting up systemd service"
mkdir -p "$jfago_dir"
chown jfago: /opt/jfago -R
# its config.ini holds the Jellyfin admin login and its database the invites
chmod 700 /opt/jfago

# No config written here: jfa-go only opens its setup page when it writes its default config itself, at its first start
# shellcheck disable=SC2119 # its arguments are optional, none needed here
cat > /etc/systemd/system/jfago.service << EOF
[Unit]
Description=An account management system for Jellyfin.
Wants=network-online.target
After=network-online.target
[Service]
# keys-visible: its own account, no user's keys are open to it
ExecStart=$(jfago_exec)
User=jfago
NoNewPrivileges=yes
Restart=on-failure
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF

# its setup page asks no login: whoever reaches it first picks the Jellyfin server and the admin login. Without nginx
# too, jfa-go stays on 127.0.0.1 until its setup is done
if [[ ! -f /install/.nginx.lock ]] && ! jfago_setup_done; then
    jfago_local_only
fi
systemctl daemon-reload -q
echo_progress_done "Service installed"

# Configure the nginx proxypass using positional parameters.
if [[ -f /install/.nginx.lock ]]; then
    #shellcheck source=sources/functions/nginx
    . /etc/swizzin/sources/functions/nginx
    bash /etc/swizzin/scripts/nginx/jfago.sh || exit 1
    if nginx_config_ok; then
        systemctl reload nginx
    else
        echo_warn "nginx refused its config (above) and was not reloaded: fix it, then run systemctl reload nginx"
    fi
fi

# Start the service. Its setup page asks no login: of this server's accounts, only the master (an SSH tunnel), nginx
# and root reach its port
local_guard_update jfago
echo_progress_start "Enabling and starting jfago"
systemctl -q enable jfago --now
if ! wait_http http://127.0.0.1:8056/ 300; then
    echo_error "jfa-go did not start (journalctl -u jfago)"
    exit 1
fi
echo_progress_done

# This file is created after installation to prevent reinstalling. You will need to remove the app first which deletes this file.
touch /install/.jfago.lock
# a config kept by box remove is already set up
if jfago_setup_done; then
    echo_success "jfago installed, with its kept settings"
    if [[ ! -f /install/.nginx.lock && -f $jfago_nginx_dropin ]]; then
        echo_info "jfa-go only answers on 127.0.0.1, as an earlier install left it: open it to the network on http://<your server>:8056 with rm ${jfago_nginx_dropin} && systemctl daemon-reload && systemctl restart jfago"
    fi
    exit 0
fi
echo_success "jfago installed but not configured"
echo_info "jfa-go only answers on 127.0.0.1, to the master's account: open its setup page through an SSH tunnel. On your computer, run ssh -L 8056:127.0.0.1:8056 <master>@<your server>, then open http://localhost:8056"
if [[ -f /install/.nginx.lock ]]; then
    echo_info "In the setup, set \"Reverse Proxy subfolder\" to /jfa-go and \"External jfa-go URL\" to https://<your server>/jfa-go: jfa-go is then on https://<your server>/jfa-go/"
else
    echo_info "Once the setup is done, open jfa-go to the network on http://<your server>:8056: rm ${jfago_nginx_dropin} && systemctl daemon-reload && systemctl restart jfago"
fi
echo_warn "Finish the setup now: until then the master's account and the services it runs can reach 127.0.0.1:8056 and configure jfa-go"
