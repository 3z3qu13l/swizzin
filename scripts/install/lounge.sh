#!/bin/bash
# Package installer for The Lounge IRC Web Client
# Author: Liara

function _install() {

    useradd lounge --system -m -d /opt/lounge

    echo_progress_start "Installing lounge from npm"
    # shellcheck disable=SC2154 # log is exported by globals.sh
    yarn --non-interactive global add thelounge >> $log 2>&1 || {
        echo_error "Lounge failed to install"
        exit 1
    }
    yarn --non-interactive cache clean >> $log 2>&1
    # shellcheck disable=SC2024 # root writes its own log: the app account must not
    sudo -u lounge bash -c "thelounge install thelounge-theme-zenburn" >> $log 2>&1
    echo_progress_done

    # as the lounge account: over a folder kept by box remove, root would follow a link it planted
    _as_user lounge mkdir -p /opt/lounge/.thelounge/
    # The Lounge merges these over its own defaults; the nginx script rewrites the host and reverseProxy lines
    _as_user lounge tee /opt/lounge/.thelounge/config.js > /dev/null << 'EOF'
"use strict";

module.exports = {
	host: undefined,
	reverseProxy: false,
	maxHistory: -1,
	theme: "thelounge-theme-zenburn",
	defaults: {
		realname: "The Lounge User",
	},
};
EOF

    chown -R lounge: /opt/lounge
    # users/*.json hold the bcrypt hash of the master's swizzin password
    chmod 700 /opt/lounge

    if [[ -f /install/.nginx.lock ]]; then
        echo_progress_start "Configuring nginx"
        bash /usr/local/bin/swizzin/nginx/lounge.sh
        systemctl reload nginx
        echo_progress_done
    else
        echo_warn_open "The Lounge" "http://<your server>:9000"
    fi

    echo_progress_start "Installing systemd service"
    cat > /etc/systemd/system/lounge.service << EOSD
[Unit]
Description=The Lounge IRC client
After=znc.service

[Service]
Type=simple
ExecStart=/usr/local/bin/thelounge start
User=lounge
Group=lounge
Restart=on-failure
RestartSec=5
StartLimitInterval=60s
StartLimitBurst=3

[Install]
WantedBy=multi-user.target
EOSD

    systemctl enable -q --now lounge 2>&1 | tee -a $log

    sleep 3
    echo_progress_done "Lounge started"
}

# _add_master: gives the master a Lounge account with their swizzin password, unless they have one
function _add_master() {
    local u password crypt
    u=$(_get_master_username)
    if [[ -e /opt/lounge/.thelounge/users/$u.json || -L /opt/lounge/.thelounge/users/$u.json ]]; then
        echo_info "$u already has a lounge account, kept as is"
        return
    fi
    echo_progress_start "Adding $u to lounge"
    password=$(_get_user_password "$u")
    if [[ -z $password ]]; then
        echo_progress_done "No password found for $u"
        echo_warn "$u not added to The Lounge"
        return
    fi
    # bcrypt with The Lounge's 11 rounds
    crypt=$(_bcrypt 11 <<< "$password") || {
        echo_progress_done "Could not hash the password of $u"
        echo_warn "$u not added to The Lounge (see $log)"
        return
    }
    _as_user lounge tee "/opt/lounge/.thelounge/users/$u.json" > /dev/null << EOU
{
	"password": "${crypt}",
	"log": true,
	"awayMessage": "",
	"networks": [],
	"sessions": {}
}
EOU
    chown -R lounge: /opt/lounge
    echo_progress_done "Added $u to lounge"
}

#shellcheck source=sources/functions/npm
. /etc/swizzin/sources/functions/npm
yarn_install || exit 1
_install
_add_master

echo_success "Lounge installed"
touch /install/.lounge.lock
