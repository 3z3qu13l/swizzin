#!/bin/bash
# Package installer for The Lounge IRC Web Client
# Author: Liara

function _install() {

    useradd lounge --system -m -d /opt/lounge

    lounge_download_latest
    echo_progress_start "Installing the zenburn theme"
    # in ~/.thelounge/packages of the lounge account
    # shellcheck disable=SC2154 # log is exported by globals.sh
    _as_user lounge env HOME=/opt/lounge "$lounge_bin" install thelounge-theme-zenburn >> "$log" 2>&1 ||
        echo_warn "Could not install The Lounge's zenburn theme (see $log)"
    echo_progress_done

    # as the lounge account: over a folder kept by box remove, root would follow a link it planted
    _as_user lounge mkdir -p "$lounge_home"
    # public: true, in a kept file, would open it to anyone, without an account
    if _as_user lounge test -s "$lounge_home/config.js"; then
        _rewrite_file lounge "$lounge_home/config.js" sed -E 's/^(\s*public:\s*)true\b/\1false/'
    fi
    # The Lounge merges these over its own defaults; the nginx script rewrites the host and reverseProxy lines, the only
    # ones set again in a kept file
    _keep_user_conf lounge "$lounge_home/config.js" host reverseProxy << 'EOF' || exit 1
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

    # users/*.json hold the bcrypt hash of the master's swizzin password
    chmod 700 /opt/lounge

    nginx_app_setup lounge "The Lounge" || echo_warn_open "The Lounge" "http://<your server>:9000"

    echo_progress_start "Installing systemd service"
    cat > /etc/systemd/system/lounge.service << EOSD
[Unit]
Description=The Lounge IRC client
After=znc.service

[Service]
# keys-visible: its own account, no user's keys are open to it
Type=simple
ExecStart=/usr/local/bin/thelounge start
User=lounge
Group=lounge
$(unit_sandbox /opt/lounge)
Restart=on-failure
RestartSec=5
StartLimitInterval=60s
StartLimitBurst=3

[Install]
WantedBy=multi-user.target
EOSD

    systemctl enable -q --now lounge 2>&1 | tee -a "$log"
    app_must_start "The Lounge" lounge _lounge_answers
    echo_progress_done "Lounge started"
}

# _add_master: gives the master a Lounge account with their swizzin password, unless they have one
function _add_master() {
    local u password crypt
    u=$(_get_master_username)
    if [[ -e $lounge_home/users/$u.json || -L $lounge_home/users/$u.json ]]; then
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
    _as_user lounge tee "$lounge_home/users/$u.json" > /dev/null << EOU
{
	"password": "${crypt}",
	"log": true,
	"awayMessage": "",
	"networks": [],
	"sessions": {}
}
EOU
    echo_progress_done "Added $u to lounge"
}

#shellcheck source=sources/functions/utils
. /etc/swizzin/sources/functions/utils
#shellcheck source=sources/functions/lounge
. /etc/swizzin/sources/functions/lounge
#shellcheck source=sources/functions/nginx
. /etc/swizzin/sources/functions/nginx
_install
_add_master

echo_success "Lounge installed"
touch /install/.lounge.lock
