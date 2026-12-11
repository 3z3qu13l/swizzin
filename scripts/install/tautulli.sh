#!/bin/bash
#
# Tautulli installer
#
# Author             :   QuickBox.IO | liara
# Ported to swizzin by liara
#
# QuickBox Copyright (C) 2017 QuickBox.io
# Licensed under GNU General Public License v3.0 GPL-3 (in short)
#
#   You may copy, distribute and modify the software as long as you track
#   changes/dates in source files. Any modifications to our software
#   including (via compiler) GPL-licensed code must also be made available
#   under the GPL along with build & install instructions.
#

#shellcheck source=sources/functions/python
. /etc/swizzin/sources/functions/python

user=$(cut -d: -f1 < /root/.master.info)

systempy3_ver=$(get_candidate_version python3)

if dpkg --compare-versions ${systempy3_ver} ge 3.12.0; then
    PYENV=True
else
    LIST='python3-dev python3-setuptools python3-pip python3-venv'
    apt_install $LIST
fi

# before the venv, which belongs to it
adduser --system --no-create-home tautulli >> "${log}" 2>&1

case ${PYENV} in
    True)
        pyenv_install
        pyenv_install_version 3.11.3
        pyenv_create_venv 3.11.3 /opt/.venv/tautulli
        chown -R tautulli: /opt/.venv/tautulli
        ;;
    *)
        python3_venv tautulli tautulli
        ;;
esac

cd /opt
echo_progress_start "Cloning latest Tautulli repo"
git clone https://github.com/Tautulli/Tautulli.git tautulli >> "${log}" 2>&1
echo_progress_done

echo_progress_start "Setting up Tautulli"
chown tautulli:nogroup -R /opt/tautulli
# the master's login from the first start: Tautulli has none, or a random one it only writes in its log
#shellcheck source=sources/functions/tautulli
. /etc/swizzin/sources/functions/tautulli
printf '[General]\nhttp_host = 0.0.0.0\nhttp_port = 8181\nhttp_root = ""\n' | runuser -u tautulli -- tee "$tautulli_config" > /dev/null
if ! tautulli_set_password "$user" "$(_get_user_password "$user")"; then
    echo_error "Could not set Tautulli's login (see $log)"
    exit 1
fi
echo_progress_done

echo_progress_start "Enabling Tautulli Systemd configuration"
cat > /etc/systemd/system/tautulli.service << PPY
[Unit]
Description=Tautulli - Stats for Plex Media Server usage
Wants=network-online.target
After=network-online.target

[Service]
ExecStart=/opt/.venv/tautulli/bin/python3 /opt/tautulli/Tautulli.py --quiet --daemon --nolaunch --config /opt/tautulli/config.ini --datadir /opt/tautulli
GuessMainPID=no
Type=forking
User=tautulli
Group=nogroup
# always: with no main PID (GuessMainPID=no), systemd sees a crash as a clean exit, which on-failure ignores
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
PPY

systemctl enable -q --now tautulli 2>&1 | tee -a $log

echo_progress_done "Tautulli started"

if [[ -f /install/.nginx.lock ]]; then
    echo_progress_start "Configuring nginx"
    while [ ! -f /opt/tautulli/config.ini ]; do
        sleep 2
    done
    bash /usr/local/bin/swizzin/nginx/tautulli.sh
    systemctl reload nginx
    echo_progress_done
else
    echo_info "Tautulli will run on port 8181"
fi
touch /install/.tautulli.lock

echo_success "Tautulli installed"
